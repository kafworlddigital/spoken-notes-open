import SwiftUI
import AVFoundation
import AppKit

final class Controller: ObservableObject {
    let mic=Microphone()
    let box=Outbox()
    @Published var inputs=[AVCaptureDevice]()
    @Published var selected=""
    @Published var active=false
    @Published var state="Paused"
    @Published var level=0.0
    @Published var items=[Clip]()
    @Published var draft=""
    @Published var error=""
    @Published var playing=""
    private var player:AVAudioPlayer?
    private var generation=0
    init(){
        mic.status={ [weak self] status,level,on in
            DispatchQueue.main.async {
                guard let self else{return}
                if !self.active && on{return}
                self.state=status;self.level=level;self.active=on
            }
        }
        mic.saved={ [weak self] in DispatchQueue.main.async {self?.refresh()} }
        refresh()
    }
    func refresh(){
        if !active{
            inputs=Microphone.devices()
            if !inputs.contains(where:{$0.uniqueID==selected}){
                selected=AVCaptureDevice.default(for:.audio)?.uniqueID ?? inputs.first?.uniqueID ?? ""
            }
        }
        do{items=try box.recent()}catch{self.error="Could not read the Clips folder."}
    }
    func save(){
        do{try box.type(draft,at:Date());draft="";error="";refresh()}
        catch{self.error="Note not saved. Your draft is still here."}
    }
    func start(){
        stopPlayback()
        generation+=1
        let now=generation
        active=true;state="Starting…";error=""
        AVCaptureDevice.requestAccess(for:.audio){ [weak self] granted in
            DispatchQueue.main.async{
                guard let self, self.active, self.generation==now else{return}
                guard granted else {
                    self.active=false;self.state="Microphone access required";return
                }
                self.mic.start(id:self.selected,outbox:self.box)
            }
        }
    }
    func pause(){
        generation+=1;active=false;level=0;state="Paused"
        mic.close();stopPlayback();refresh()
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

struct Notebook:View {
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
                    .disabled(!model.active && model.selected.isEmpty)
            }
            HStack{
                Circle().fill(model.active ? Color.orange : Color.secondary).frame(width:8,height:8)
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
        .onDisappear{model.pause()}
    }
}
final class AppDelegate:NSObject,NSApplicationDelegate {
    let model=Controller()
    func applicationDidFinishLaunching(_ notification:Notification){
        NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        model.pause()
        if model.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {return .terminateNow}
        model.save()
        return model.draft.isEmpty ? .terminateNow : .terminateCancel
    }
}
@main
struct SpokenNotes:App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        Window("Spoken Notes Local",id:"notebook"){
            Notebook(model:delegate.model)
        }.defaultSize(width:680,height:610)
    }
}
