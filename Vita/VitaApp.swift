import SwiftUI

@MainActor final class Store: ObservableObject {
    @Published private(set) var journal = Journal()
    @Published var foods = [Food]()
    @Published var ready = false
    @Published var failure: String?
    @Published var message: String?
    @Published var busy = false
    @Published var revision = 0
    @Published var day = Date()
    @Published var capture = false
    @Published var tab = 0
    let vault = Vault(root:URL.applicationSupportDirectory.appendingPathComponent("Vita",isDirectory:true))
    func start() async {
        failure = nil
        let v = vault
        do {
            let result = try await Task.detached {
                guard let url = Bundle.main.url(forResource:"Foods",withExtension:"json") else { throw VitaError("找不到离线食物库") }
                let catalog = try JSONDecoder().decode([Food].self,from:Data(contentsOf:url))
                return (try v.open(),catalog)
            }.value
            journal = result.0
            foods = result.1
            ready = true
        } catch { failure = error.localizedDescription }
    }
    func change(photo: Data? = nil, _ body: @escaping (inout Journal,String?) -> Void,
                done: @escaping () -> Void = {}) {
        guard !busy else { return }
        busy = true
        let v = vault, old = journal
        Task {
            do {
                let name = try await Task.detached { try photo.map { try v.addPhoto($0) } }.value
                var next = old
                body(&next,name)
                let snapshot = next
                try await Task.detached {
                    try v.save(snapshot)
                    v.removeUnusedPhotos(previous:old,current:snapshot)
                }.value
                withAnimation(.snappy) { journal = snapshot }
                revision += 1
                busy = false
                done()
            } catch { busy = false; message = error.localizedDescription }
        }
    }
    func restore(_ url: URL, done: @escaping () -> Void) {
        guard !busy else { return }
        busy = true
        let v = vault, before = journal
        Task {
            defer { busy = false }
            do {
                journal = try await Task.detached {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try v.restore(Data(contentsOf:url),current:before)
                }.value
                revision += 1
                day = Date()
                done()
            } catch { message = error.localizedDescription }
        }
    }
}
extension Color {
    static let lagoon = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(red:0.37,green:0.89,blue:0.75,alpha:1) :
            UIColor(red:0.01,green:0.46,blue:0.38,alpha:1)
    })
}
extension View {
    func errors(_ store: Store) -> some View {
        alert("Vita",isPresented:Binding(get:{store.message != nil},set:{if !$0 {store.message = nil}})) {
            Button("知道了",role:.cancel) {}
        } message: { Text(store.message ?? "") }
    }
}
@main struct VitaApp: App {
    @StateObject private var store = Store()
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some Scene {
        WindowGroup {
            Group {
                if let error = store.failure {
                    ContentUnavailableView {
                        Label("暂时无法打开记录",systemImage:"lock.doc")
                    } description: {
                        Text("\(error)\n已停止写入。请解锁设备后重试，勿卸载应用。")
                    } actions: { Button("重试") { Task { await store.start() } } }
                } else if !store.ready {
                    ProgressView("正在打开 Vita").task { await store.start() }
                } else if !store.journal.onboarded {
                    NavigationStack { ProfileEditor(profile:store.journal.profile,first:true) }
                } else { HomeTabs() }
            }
            .environmentObject(store).environment(\.locale, Locale(identifier:"zh_CN"))
            .tint(.lagoon).errors(store)
            .sensoryFeedback(.success,trigger:store.revision)
            .transaction { if reduced { $0.animation = nil; $0.disablesAnimations = true } }
        }
    }
}
struct HomeTabs: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) var phase
    @State var lastToday = Date()
    var body: some View {
        TabView(selection:Binding(get:{store.tab},set:{ next in
            if next == 2 { store.capture = true } else { store.tab = next }
        })) {
            Tab("今日",systemImage:"house.fill",value:0) { Dashboard() }
            Tab("饮食",systemImage:"fork.knife",value:1) { MealLog() }
            // The selection binding opens the cover and preserves the current tab.
            Tab("拍照",systemImage:"camera.circle.fill",value:2) { Color.clear }
            Tab("趋势",systemImage:"chart.xyaxis.line",value:3) { Trends() }
            Tab("我的",systemImage:"person.crop.circle",value:4) { ProfileView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sensoryFeedback(.impact(weight:.light),trigger:store.capture)
        .fullScreenCover(isPresented:$store.capture) { CaptureView().errors(store) }
        .onChange(of:phase) { _,new in if new == .active { rollDay() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in rollDay() }
    }
    func rollDay() {
        let cal = Calendar.current
        if cal.isDate(store.day,inSameDayAs:lastToday) && !cal.isDateInToday(lastToday) { store.day = Date() }
        lastToday = Date()
    }
}
