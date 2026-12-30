import Foundation
import AVFoundation
import AudioToolbox

// A sustained rise above the noise floor opens a clip. Sound is not proof of speech.
final class SoundGate {
    var save: (Request,Bool)throws->Void
    var context: ()->String
    var stamp: ()->Date = Date.init
    var samples=Data(), before=Data(), recording=Data()
    var id:String?, category="", quiet=0, strong=0
    private var floor=0.0003
    private var lastCheckpoint=0
    init(context:@escaping ()->String,save:@escaping (Request,Bool)throws->Void){
        self.context=context;self.save=save
    }
    func feed(_ pcm:Data) throws -> Double {
        samples.append(pcm)
        var peak=0.0
        while samples.count>=640 {
            let frame=Data(samples.prefix(640))
            samples.removeFirst(640)
            let power=frame.withUnsafeBytes { ptr -> Double in
                var sum=0.0
                for value in ptr.bindMemory(to:Int16.self) {
                    let v=Double(Int16(littleEndian:value))/32768.0
                    sum+=v*v
                }
                return sqrt(sum/320.0)
            }
            peak=max(peak,power)
            let threshold=max(0.0012,min(0.012,floor*3.2))
            if power<threshold {floor=floor*0.988+power*0.012}
            before.append(frame)
            if before.count>38400 {before.removeFirst(before.count-38400)}
            if id==nil {
                strong=power>threshold ? strong+1 : max(0,strong-1)
                if strong<3 {continue}
                id=newID(stamp().addingTimeInterval(-Double(before.count)/32000))
                recording=Data(before)
                category=context()
                quiet=0; lastCheckpoint=0
            } else {
                recording.append(frame)
            }
            quiet=power>threshold*0.67 ? 0 : quiet+1
            if quiet>=115 || recording.count>=1_440_000 || (recording.count>=960_000 && quiet>24) {
                try flush()
                if before.count>19200 {before.removeFirst(before.count-19200)}
            } else if recording.count-lastCheckpoint>=96000 {
                try persist(true)
                lastCheckpoint=recording.count
            }
        }
        return peak
    }
    private func persist(_ partial:Bool) throws {
        guard let id else {return}
        var audio=recording
        if audio.count<6400 {audio.append(Data(count:6400-audio.count))}
        try save(Request(op:"clip",id:id,pcm:audio,context:category),partial)
    }
    func flush() throws {
        try persist(false)
        id=nil
        recording=Data();strong=0;quiet=0;lastCheckpoint=0
    }
    func stop() throws {
        try flush()
        before=Data();samples=Data();floor=0.0003
    }
}

enum InputEvent {
    case samples(recording: Bool, level: Double)
    case saved
    case stopped(error: String?)
}

protocol AudioInput: AnyObject {
    func inputs() -> (devices: [AVCaptureDevice], preferred: String?)
    func requestAccess(_ completion: @escaping (Bool) -> Void)
    func start(id: String, outbox: Outbox, report: @escaping (InputEvent) -> Void)
    func pause()
    func close()
}

final class Microphone: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, AudioInput {
    private let queue=DispatchQueue(label:"local.spokennotes.audio",qos:.userInitiated)
    private var session:AVCaptureSession?
    private var gate:SoundGate?
    private var converter:AVAudioConverter?
    private var received=Date(),meterAt=Date.distantPast
    private let format=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:true)!
    private var generation=UUID()
    private let contextLock=NSLock()
    private var category="Mac"
    private var report: ((InputEvent) -> Void)?

    func inputs() -> (devices: [AVCaptureDevice], preferred: String?) {
        (Self.devices(), AVCaptureDevice.default(for: .audio)?.uniqueID)
    }

    func requestAccess(_ completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio, completionHandler: completion)
    }

    static func devices()->[AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes:[.microphone,.external],mediaType:.audio,position:.unspecified)
            .devices.filter{$0.isConnected && $0.hasMediaType(.audio)}.sorted{
                ($0.localizedName.contains("MacBook") ? 0 : 1,$0.localizedName) < ($1.localizedName.contains("MacBook") ? 0 : 1,$1.localizedName)
            }
    }
    func setContext(_ value:String){
        contextLock.lock();category=value;contextLock.unlock()
    }
    private func currentContext()->String {
        contextLock.lock();defer{contextLock.unlock()};return category
    }
    func start(id: String, outbox: Outbox, report: @escaping (InputEvent) -> Void) {
        queue.async { [self] in
            guard session == nil else { report(.stopped(error: "Microphone already in use.")); return }
            self.report = report
            do {
                guard AVCaptureDevice.authorizationStatus(for:.audio) == .authorized,
                      let device=Self.devices().first(where:{$0.uniqueID==id}) else{throw Problem.audio}
                let s=AVCaptureSession()
                let input=try AVCaptureDeviceInput(device:device)
                let output=AVCaptureAudioDataOutput()
                guard s.canAddInput(input) else {throw Problem.audio}
                s.addInput(input)
                guard s.canAddOutput(output) else {throw Problem.audio}
                s.addOutput(output)
                output.setSampleBufferDelegate(self,queue:queue)
                gate=SoundGate(context:{[weak self] in self?.currentContext() ?? "Mac"}) { item,partial in
                    try outbox.write(item,partial:partial)
                    if !partial {report(.saved)}
                }
                session=s
                generation=UUID()
                s.startRunning()
                guard s.isRunning else{throw Problem.audio}
                received=Date()
                // Running is not proof of input. Only converted samples turn the switch on.
                meterAt = .distantPast
                check(generation)
            } catch { finish("Check the microphone and try again") }
        }
    }
    private func check(_ token:UUID){
        queue.asyncAfter(deadline:.now()+3){[weak self] in
            guard let self,self.generation==token,let session=self.session else{return}
            if !session.isRunning || Date().timeIntervalSince(self.received)>8 {
                self.finish("Input stopped. Choose a microphone and restart.")
            } else {self.check(token)}
        }
    }
    func pause(){queue.async{[self] in finish(nil)}}
    func close(){queue.sync{finish(nil)}}
    private func finish(_ message:String?){
        generation=UUID()
        let old=session
        session=nil
        old?.stopRunning()
        for output in old?.outputs ?? [] {
            (output as? AVCaptureAudioDataOutput)?.setSampleBufferDelegate(nil,queue:nil)
        }
        var text=message
        do {
            if let converter,let gate { _=try gate.feed(Self.drain(converter)) }
        } catch {text="The audio device stopped before the last samples arrived."}
        do {try gate?.stop()}catch{text="Could not save the last sound. Check free space."}
        gate=nil;converter=nil
        report?(.stopped(error: text))
        report = nil
    }
    static func drain(_ converter:AVAudioConverter)throws->Data {
        guard let out=AVAudioPCMBuffer(pcmFormat:converter.outputFormat,frameCapacity:8192) else {throw Problem.audio}
        var err:NSError?
        let result=converter.convert(to:out,error:&err){_,flag in
            flag.pointee = .endOfStream
            return nil
        }
        guard result != .error,err==nil,let ptr=out.int16ChannelData else{throw Problem.audio}
        return Data(bytes:ptr[0],count:Int(out.frameLength)*2)
    }
    static func pcm(_ sample:CMSampleBuffer,converter:inout AVAudioConverter?,to format:AVAudioFormat)throws->Data {
        guard let desc=CMSampleBufferGetFormatDescription(sample) else {throw Problem.audio}
        guard let stream=CMAudioFormatDescriptionGetStreamBasicDescription(desc),
              let inputFormat=AVAudioFormat(streamDescription:stream) else{throw Problem.audio}
        let count=CMSampleBufferGetNumSamples(sample)
        guard count>0,count<=500000,inputFormat.sampleRate>0,
              let inBuf=AVAudioPCMBuffer(pcmFormat:inputFormat,frameCapacity:AVAudioFrameCount(count)) else {throw Problem.audio}
        inBuf.frameLength=AVAudioFrameCount(count)
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sample,at:0,frameCount:Int32(count),into:inBuf.mutableAudioBufferList)==noErr else {throw Problem.audio}
        if converter?.inputFormat != inputFormat {
            converter=AVAudioConverter(from:inputFormat,to:format)
            converter?.primeMethod = .normal
        }
        let capacity=AVAudioFrameCount(Double(count)*format.sampleRate/inputFormat.sampleRate)+128
        guard let converter,let out=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:capacity) else{throw Problem.audio}
        var sent=false,err:NSError?
        let result=converter.convert(to:out,error:&err){_,flag in
            if sent {flag.pointee = .noDataNow;return nil}
            sent=true;flag.pointee = .haveData;return inBuf
        }
        guard result != .error,err==nil,let ptr=out.int16ChannelData else{throw Problem.audio}
        return Data(bytes:ptr[0],count:Int(out.frameLength)*2)
    }
    func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection){
        guard let s=session,s.outputs.contains(where:{$0 === output}),let gate else{return}
        do {
            let now=Date()
            let data=try Self.pcm(sampleBuffer,converter:&converter,to:format)
            guard !data.isEmpty else{return}
            received=now
            let power=try gate.feed(data)
            if now.timeIntervalSince(meterAt)>0.09 {
                meterAt=now
                report?(.samples(recording: gate.id != nil, level: min(1,sqrt(power*7))))
            }
        } catch {finish("Input or storage problem. Recording paused.")}
    }
}
