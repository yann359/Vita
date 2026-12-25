import SwiftUI
import PhotosUI

struct CaptureView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var scene
    @Environment(\.accessibilityReduceMotion) var reduced
    @StateObject var camera = Camera()
    @Namespace var glass
    @State var picked: PhotosPickerItem?
    @State var image: Data?
    @State var flash = false
    @State var menu = false
    @State var consent = false
    @State var status = ""
    @State var failure: String?
    @State var work: Task<Void,Never>?
    @State var draft: Meal?
    @State var unmatched = [Candidate]()
    @State var cropping = false
    @State var scale = 0.75
    @State var x = 0.5
    @State var y = 0.5
    var active: Bool { image == nil && scene == .active && draft == nil && status.isEmpty }
    var crop: CGRect { CGRect(x:x*(1-scale),y:y*(1-scale),width:scale,height:scale) }
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image, let ui = UIImage(data:image) {
                Image(uiImage:ui).resizable().scaledToFit()
                    .overlay { photoOverlay }
                    .transition(.scale(scale:0.88).combined(with:.opacity))
                    .padding(.vertical,105)
            } else {
                Viewfinder(camera:camera).ignoresSafeArea()
                if let issue = camera.issue {
                    VStack(spacing:16) {
                        Text(issue).multilineTextAlignment(.center)
                        Button("重试") { Task { await camera.start() } }
                        Link("打开设置",destination:URL(string:UIApplication.openSettingsURLString)!)
                    }.padding().background(.regularMaterial,in:.rect(cornerRadius:28)).padding()
                }
            }
            VStack {
                HStack {
                    Button("关闭",systemImage:"xmark") { work?.cancel(); dismiss() }
                    Spacer()
                    if image != nil && !cropping && status.isEmpty {
                        Button("裁剪",systemImage:"crop") { cropping = true }
                    }
                }.buttonStyle(.glass).labelStyle(.iconOnly).controlSize(.large)
                Spacer()
                if !status.isEmpty {
                    HStack { ProgressView(); Text(status); Button("取消") { work?.cancel(); status = "" } }
                        .padding().glassEffect()
                } else if cropping {
                    VStack {
                        Slider(value:$scale,in:0.25...1) { Text("区域大小") }
                        HStack {
                            Button("取消") { cropping = false }
                            Spacer()
                            Button("应用裁剪") { if let image { prepare(image,crop:crop) }; cropping = false }
                        }
                    }.padding().background(.regularMaterial,in:.rect(cornerRadius:26))
                } else {
                    if let failure { Text(failure).padding().background(.regularMaterial,in:.rect(cornerRadius:18)) }
                    if image != nil {
                        HStack {
                            Button("重拍") { failure = nil; image = nil }
                            Button("本机识别") { analyze(cloud:false) }
                            Button("云端分析") { consent = true }
                        }.buttonStyle(.glass)
                        Button("手动记录") { edit([]) }.padding(10).glassEffect()
                    } else { controls }
                }
            }.padding()
        }
        // Keep the viewfinder dark without setting a preference on the presenting window.
        .environment(\.colorScheme, .dark)
        .tint(.white)
        .task(id:active) { if active { await camera.start() } else { camera.stop() } }
        .onDisappear { work?.cancel(); camera.stop() }
        .onChange(of:camera.data) { _,raw in if let raw { camera.data = nil; prepare(raw) } }
        .onChange(of:picked) { _,item in
            guard let item else { return }
            status = "正在读取照片"
            work = Task {
                defer { picked = nil }
                do {
                    guard let data = try await item.loadTransferable(type:Data.self) else { throw VitaError("无法读取图片") }
                    try Task.checkCancellation()
                    prepare(data)
                } catch { if !Task.isCancelled { status = ""; failure = error.localizedDescription } }
            }
        }
        .alert("上传这一张照片？",isPresented:$consent) {
            Button("取消",role:.cancel) {}
            Button("同意上传") { analyze(cloud:true) }
        } message: {
            Text("将处理后的图片发往 OpenAI，使用个人 API 额度，可能计费。不会发送档案、历史记录或定位标签。图片中的可见信息也会上传。")
        }
        .sheet(item:$draft) { meal in
            MealEditor(meal:meal,image:image,pending:unmatched) { store.capture = false }
                .tint(.lagoon).errors(store)
        }
        .sensoryFeedback(.selection,trigger:draft?.id)
    }
    @ViewBuilder var photoOverlay: some View {
        if cropping {
            GeometryReader { g in
                let size = g.size
                Rectangle().stroke(.white,lineWidth:2)
                    .frame(width:size.width*scale,height:size.height*scale)
                    .position(x:size.width*crop.midX,y:size.height*crop.midY)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(coordinateSpace:.named("crop")).onChanged { event in
                        let d = max(0.001,1-scale)
                        x = min(1,max(0,(event.location.x/size.width-scale/2)/d))
                        y = min(1,max(0,(event.location.y/size.height-scale/2)/d))
                    })
            }.coordinateSpace(name:"crop")
        } else if !status.isEmpty && !reduced {
            GeometryReader { g in
                PhaseAnimator([false,true]) { phase in
                    LinearGradient(colors:[.clear,.mint.opacity(0.45),.white],startPoint:.top,endPoint:.bottom)
                        .frame(height:54).offset(y:phase ? max(0,g.size.height-54) : 0)
                } animation: { _ in .easeInOut(duration:1.4) }
            }
        }
    }
    var controls: some View {
        VStack(spacing:20) {
            GlassEffectContainer(spacing:16) {
                HStack {
                    if menu {
                        Button("手动添加") { edit([]) }.padding(12).glassEffect(.regular.interactive()).glassEffectID("manual",in:glass)
                        if camera.hasFlash {
                            Button(flash ? "关闭闪光" : "开启闪光") { flash.toggle() }
                                .padding(12).glassEffect(.regular.interactive()).glassEffectID("flash",in:glass)
                        }
                    }
                    Button("工具",systemImage:"ellipsis") { withAnimation(.spring) { menu.toggle() } }
                        .labelStyle(.iconOnly).frame(width:48,height:48).glassEffect(.regular.interactive()).glassEffectID("tools",in:glass)
                }
            }
            HStack {
                PhotosPicker(selection:$picked,matching:.images) {
                    Label("相册",systemImage:"photo.on.rectangle").labelStyle(.iconOnly).frame(width:52,height:52).glassEffect()
                }
                Spacer()
                Button { camera.snap(flash:flash) } label: {
                    Circle().fill(.white).padding(5).overlay(Circle().stroke(.white,lineWidth:3)).frame(width:78,height:78)
                }.buttonStyle(Shutter()).accessibilityLabel("拍照").disabled(camera.taking || camera.issue != nil)
                Spacer()
                Button("手动",systemImage:"square.and.pencil") { edit([]) }
                    .labelStyle(.iconOnly).frame(width:52,height:52).glassEffect()
            }.font(.title2).padding(.horizontal,12)
        }
    }
    func prepare(_ data: Data,crop: CGRect? = nil) {
        failure = nil
        status = "正在校正照片"
        work = Task {
            do {
                let normalized = try await Task.detached { try Photo.normalize(data,crop:crop) }.value
                try Task.checkCancellation()
                withAnimation(.snappy) { image = normalized }
                analyze(cloud:false)
            } catch { if !Task.isCancelled { status = ""; failure = error.localizedDescription } }
        }
    }
    func analyze(cloud: Bool) {
        guard let image else { return }
        failure = nil
        status = cloud ? "等待云端分析" : "正在本机识别"
        work = Task {
            do {
                let service: any Recognizer = cloud ? CloudVision(model:store.journal.profile.model) : LocalVision()
                let picks = try await service.identify(image,foods:store.foods)
                try Task.checkCancellation()
                status = ""
                edit(picks)
            } catch { if !Task.isCancelled { status = ""; failure = error.localizedDescription } }
        }
    }
    func edit(_ picks: [Candidate]) {
        var meal = Meal(date:store.day)
        meal.items = picks.compactMap { $0.portion(in:store.foods) }
        unmatched = picks.filter { $0.portion(in:store.foods) == nil }
        draft = meal
    }
}
struct Shutter: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(duration:0.24,bounce:0.32),value:configuration.isPressed)
    }
}
