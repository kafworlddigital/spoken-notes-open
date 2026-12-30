import SwiftUI
import AVFoundation
import AppKit

@MainActor final class Controller: ObservableObject {
    private let mic: AudioInput
    let box: Outbox
    @Published var inputs=[AVCaptureDevice]()
    @Published var selected=""
    @Published private(set) var capture = MicDisplay.off
    @Published var state="Paused"
    @Published var level=0.0
    @Published var items=[Clip]()
    @Published var draft=""
    @Published var error=""
    @Published var playing=""
    private var player:AVAudioPlayer?
    private var generation=0
    var active: Bool {
        switch capture {
        case .requesting, .starting, .on, .pausing: return true
        default: return false
        }
    }
    var display: MicDisplay {
        if !playing.isEmpty { return .unavailable("Stop playback before listening.") }
        if !active && selected.isEmpty { return .unavailable("Choose a microphone.") }
        return capture
    }
    init(mic: AudioInput = Microphone(), box: Outbox = Outbox()) {
        self.mic = mic
        self.box = box
        refresh()
    }
    func refresh(){
        if !active{
            let available = mic.inputs()
            inputs = available.devices
            if !inputs.contains(where:{$0.uniqueID==selected}){
                selected = available.preferred ?? inputs.first?.uniqueID ?? ""
            }
        }
        do{items=try box.recent()}catch{self.error="Could not read the Clips folder."}
    }
    func save(){
        do{try box.type(draft,at:Date());draft="";error="";refresh()}
        catch{self.error="Note not saved. Your draft is still here."}
    }
    func start() {
        guard !active, !selected.isEmpty, playing.isEmpty else { return }
        generation += 1
        let token = generation
        capture = .requesting
        state = "Waiting for microphone access…"
        error = ""
        mic.requestAccess { [weak self] granted in
            DispatchQueue.main.async {
                guard let self, self.generation == token, self.capture == .requesting else { return }
                guard granted else {
                    self.state = "Allow microphone access in Privacy & Security."
                    self.capture = .unavailable(self.state)
                    return
                }
                self.capture = .starting
                self.state = "Starting…"
                self.mic.start(id: self.selected, outbox: self.box) { [weak self] event in
                    DispatchQueue.main.async {
                        guard let self, self.generation == token, self.active else { return }
                        self.receive(event)
                    }
                }
            }
        }
    }
    private func receive(_ event: InputEvent) {
        switch event {
        case .samples(let recording, let meter):
            guard capture == .starting || capture == .on else { return }
            if capture != .on { capture = .on }
            state = recording ? "Capturing sound" : "Listening"
            level = meter
        case .saved:
            refresh()
        case .stopped(let reason):
            capture = reason.map(MicDisplay.failed) ?? .off
            state = reason ?? "Paused"
            level = 0
            refresh()
        }
    }
    func pause() {
        guard active, capture != .pausing else { return }
        if capture == .requesting {
            receive(.stopped(error: nil))
        } else {
            capture = .pausing
            state = "Pausing…"
            mic.pause()
        }
    }
    func close() {
        // Closing must wait for the last clip, even if a pause is already queued.
        generation += 1
        mic.close()
        stopPlayback()
        if active { receive(.stopped(error: nil)) }
    }
    func stopPlayback(){player?.stop();player=nil;playing=""}
    func play(_ item:Clip){
        guard !active else{return}
        if playing==item.id {stopPlayback();return}
        stopPlayback()
        do{
            let next=try AVAudioPlayer(contentsOf:item.url)
            guard next.play() else{throw Problem.audio}
            player=next;playing=item.id
            DispatchQueue.main.asyncAfter(deadline:.now()+next.duration+0.25){ [weak self,weak next] in
                if let self, self.player === next {self.stopPlayback()}
            }
        }catch{self.error="Could not play this clip."}
    }
}

@MainActor struct Notebook:View {
    @ObservedObject var model:Controller
    var body: some View{
        VStack(alignment:.leading,spacing:16){
            HStack {
                Image(systemName:"waveform").font(.title).foregroundStyle(Color.accentColor)
                Text("Spoken Notes").font(.title2.bold())
                Spacer()
                Button("Show files"){NSWorkspace.shared.open(model.box.directory)}
            }
            Text("Choose a microphone and start when everyone present agrees. Sound opens a clip. Pausing ends it.").foregroundStyle(.secondary)
            HStack {
                Picker("Microphone",selection:$model.selected) {
                    if model.inputs.isEmpty{Text("No microphone").tag("")}
                    ForEach(model.inputs,id:\.uniqueID){Text($0.localizedName).tag($0.uniqueID)}
                }.disabled(model.active)
                Button(model.active ? "Pause & save" : "Start listening"){
                    if model.active{model.pause()}else{model.start()}
                }.buttonStyle(.borderedProminent).tint(model.active ? .red : .blue)
                    .disabled(model.capture == .pausing || !model.playing.isEmpty || (!model.active && model.selected.isEmpty))
            }
            HStack{
                Circle().fill(model.capture == .on ? Color.orange : Color.secondary).frame(width:8,height:8)
                Text(model.state)
                ProgressView(value:model.level).frame(maxWidth:160).tint(.blue)
            }
            Divider()
            HStack{
                TextField("Save a thought, even with the mic off",text:$model.draft)
                    .textFieldStyle(.roundedBorder).onSubmit{
                        if !model.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { model.save() }
                    }
                Button("Save note"){model.save()}.disabled(model.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            if !model.error.isEmpty{Text(model.error).foregroundStyle(.orange)}
            HStack{
                Text("Recent notes").font(.headline)
                Spacer()
                Button("Refresh"){model.refresh()}
            }
            List(model.items){item in
                HStack(spacing:12){
                    Image(systemName:item.audio ? "waveform" : "text.alignleft").frame(width:22)
                    VStack(alignment:.leading){
                        Text(item.preview).lineLimit(3)
                        Text(item.date.formatted(date:.abbreviated,time:.standard)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if item.audio{Button(model.playing==item.id ? "Stop" : "Play"){model.play(item)}.disabled(model.active)}
                }.padding(.vertical,5)
            }.overlay{if model.items.isEmpty {Text("Your first thought will appear here.").foregroundStyle(.secondary)}}
            Text("Saved on this Mac. Pause before playback. Closing this window ends capture.").font(.caption).foregroundStyle(.secondary)
        }.padding(24).frame(minWidth:590,minHeight:500)
    }
}
@MainActor final class AppDelegate:NSObject,NSApplicationDelegate {
    let model=Controller()
    lazy var panel = MicrophonePanel(model: model)
    func applicationDidFinishLaunching(_ notification:Notification){
        NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        model.close()
        if model.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {return .terminateNow}
        model.save()
        return model.draft.isEmpty ? .terminateNow : .terminateCancel
    }
}
@main
@MainActor struct SpokenNotes:App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @AppStorage("showFloatingMicrophone") private var showMicrophone = true
    var body: some Scene {
        Window("Spoken Notes Local",id:"notebook"){
            Notebook(model:delegate.model)
                .background(NotebookWindow(panel: delegate.panel, enabled: showMicrophone))
        }.defaultSize(width:680,height:610)
        .commands {
            CommandGroup(after: .toolbar) {
                Toggle("Show floating microphone", isOn: $showMicrophone)
            }
        }
    }
}
