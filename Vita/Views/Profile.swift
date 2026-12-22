import SwiftUI
import UniformTypeIdentifiers

struct ProfileView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ProfileEditor(profile:store.journal.profile) } label: {
                        Label("个人档案与目标",systemImage:"person.crop.circle")
                    }
                    LabeledContent("健康目标",value:store.journal.profile.goal)
                    LabeledContent("热量参考",value:(store.journal.profile.target("1008")?.pretty ?? "未知")+" kcal")
                }
                Section {
                    NavigationLink { AISettings(model:store.journal.profile.model) } label: {
                        Label("AI 识别",systemImage:"viewfinder")
                    }
                    NavigationLink { BackupView() } label: { Label("数据与备份",systemImage:"externaldrive") }
                }
                Section("数据依据") {
                    Link("USDA FoodData Central · SR Legacy",destination:URL(string:"https://fdc.nal.usda.gov/download-datasets/")!)
                    Link("FDA · 食品标签每日参考值",destination:URL(string:"https://www.fda.gov/food/nutrition-facts-label/daily-value-nutrition-and-supplement-facts-labels")!)
                    Link("加拿大卫生部 · 膳食参考摄入量",destination:URL(string:"https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables.html")!)
                    Text("餐馆菜按美国数据库中的相近做法估算。实际配方可能不同，请核对油盐、生熟与重量。饮食偏好和过敏记录仅供个人查阅，不能用于排除过敏原。")
                }.font(.subheadline)
                LabeledContent("Vita",value:Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")
            }.navigationTitle("我的")
        }
    }
}
struct ProfileEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var profile: Profile
    var first = false
    @State private var birthday = Date()
    var body: some View {
        Form {
            if first {
                VStack(alignment:.leading,spacing:12) {
                    Image(systemName:"leaf.fill").font(.largeTitle).foregroundStyle(Color.lagoon)
                    Text("拍下每一餐，了解每一天。").font(.title2.bold())
                    Text("档案仅保存在本机。以下均可选填，稍后可在「我的」调整。").foregroundStyle(.secondary)
                    Button("先体验，使用通用参考值") { commit(Profile()) }.buttonStyle(.glassProminent)
                }.padding(.vertical,10)
            }
            Section("个人信息") {
                Picker("性别",selection:$profile.sex) { ForEach(["未填写","女","男"],id:\.self) { Text($0) } }
                Toggle("填写出生日期",isOn:Binding(get:{profile.birth != nil},set:{ profile.birth = $0 ? birthday : nil }))
                if profile.birth != nil {
                    DatePicker("出生日期",selection:Binding(get:{profile.birth ?? birthday},set:{profile.birth = $0; birthday = $0}),
                               in:...Date(),displayedComponents:.date)
                }
                NumberEntry(label:"身高 cm",value:$profile.height)
                NumberEntry(label:"体重 kg",value:$profile.weight)
                Picker("活动水平",selection:$profile.activity) {
                    Text("久坐").tag(1.2)
                    Text("轻度").tag(1.375)
                    Text("中度").tag(1.55)
                    Text("较高").tag(1.725)
                }
                Picker("健康目标",selection:$profile.goal) {
                    ForEach(["保持体重","减脂","增肌","均衡营养","自定义目标"],id:\.self) { Text($0) }
                }
                TextField("饮食偏好",text:$profile.diet)
                TextField("过敏食物",text:$profile.allergy)
            }
            Section("维持体重参考") {
                if let kcal = profile.estimate {
                    Button("采用估算值 · \(kcal.pretty) kcal") { profile.goals["1008"] = kcal }
                } else { Text("19–78 岁成人可填写性别、生日、身高与体重查看估算。") }
                Text("Mifflin–St Jeor 静息能量 × 活动系数 \(profile.activity.formatted())。活动系数仅为粗估，目标选择不会自动扣减热量。孕哺、未成年人及特殊健康情况请咨询专业人士。")
                    .font(.footnote).foregroundStyle(.secondary)
                Link("查看公式来源",destination:URL(string:"https://pubmed.ncbi.nlm.nih.gov/2305711/")!)
            }
            Section {
                ForEach(Nutrient.all) { n in
                    LabeledContent("\(n.name) · \(n.unit)") {
                        TextField(n.daily?.pretty ?? "未设置",value:$profile.goals[n.id],format:.number.grouping(.never))
                            .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                    }
                }
            } header: { Text("自定义参考值") } footer: {
                Text("留空采用 FDA 标签每日参考值，热量基准 2000 kcal。总糖未设通用目标。饱和脂肪、钠、胆固醇为限制项，无需刻意达到。")
            }
        }.navigationTitle(first ? "欢迎使用 Vita" : "个人档案").scrollDismissesKeyboard(.interactively)
            .toolbar { Button(first ? "开始" : "保存") { commit(profile) }.disabled(store.busy) }
    }
    func commit(_ p: Profile) {
        guard (0...300).contains(p.height),(0...700).contains(p.weight) else { store.message = "请检查身高和体重"; return }
        store.change({ j,_ in
            if p.weight > 0 && p.weight != j.profile.weight { j.weights.append(Reading(date:Date(),value:p.weight)) }
            j.profile = p
            j.onboarded = true
        }) { if !first { dismiss() } }
    }
}
struct AISettings: View {
    @EnvironmentObject var store: Store
    @State var model: String
    @State private var key = ""
    @State private var configured = false
    var body: some View {
        Form {
            Section("本机识别 · 默认") {
                Text("Vision 对整张和局部图片分类，匹配离线食材。无需联网或密钥。无法推断准确份量，请手动输入重量。")
            }
            Section("可选 · OpenAI") {
                TextField("支持图片及 JSON 的模型",text:$model).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField(configured ? "已保存，留空不更改" : "个人 API 密钥",text:$key)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("保存设置") {
                    do {
                        if !key.isEmpty { try KeyStore.set(key.trimmingCharacters(in:.whitespacesAndNewlines)) }
                        key = ""
                        configured = try KeyStore.read() != nil
                        store.change({ j,_ in j.profile.model = model }) { store.message = "设置已保存" }
                    } catch { store.message = error.localizedDescription }
                }.disabled(model.isEmpty || store.busy)
                if configured {
                    Button("移除密钥",role:.destructive) {
                        do { try KeyStore.set(""); configured = false; key = "" }
                        catch { store.message = error.localizedDescription }
                    }
                }
            }
            Text("每次上传前征求同意。可从结果返回照片再选云端分析。API 按服务商规则计费。密钥仅存于本机钥匙串，不进入备份。")
        }.navigationTitle("AI 识别").onAppear {
            do { configured = try KeyStore.read() != nil } catch { store.message = error.localizedDescription }
        }
    }
}
struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.data,.json,.commaSeparatedText] }
    let data: Data
    init(_ data: Data) { self.data = data }
    init(configuration:ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}
struct BackupView: View {
    @EnvironmentObject var store: Store
    @State private var file: ExportFile?
    @State private var kind: UTType = .data
    @State private var showing = false
    @State private var importing = false
    @State private var selected: URL?
    @State private var copies = [URL]()
    @State private var working = false
    var body: some View {
        List {
            Section("保存到文件") {
                Button("完整备份（含照片）") { export(.data) }
                Button("导出 JSON（不含照片文件）") { export(.json) }
                Button("导出 CSV（饮食、饮水与体重）") { export(.commaSeparatedText) }
                if working || store.busy { ProgressView("正在处理") }
            }
            Section("恢复") {
                Button("选择完整备份") { importing = true }
                Text("先校验内容和照片，再自动保留本机当前副本，最后替换记录。导出文件未加密，请妥善保管。卸载或更换签名前请先完整备份。").font(.footnote)
            }
            if !copies.isEmpty {
                Section("恢复前副本 · UTC") {
                    ForEach(copies,id:\.self) { url in
                        Button(String(url.lastPathComponent.prefix(19))) { selected = url }
                    }
                }
            }
        }.navigationTitle("数据与备份").disabled(working || store.busy)
            .onAppear { refresh() }
            .fileExporter(isPresented:$showing,document:file,contentType:kind,defaultFilename:kind == .data ? "Vita.vitabackup" : "Vita") { result in
                file = nil
                if case .failure(let e) = result { store.message = e.localizedDescription }
            }
            .fileImporter(isPresented:$importing,allowedContentTypes:[.data]) { result in
                do { selected = try result.get() } catch { store.message = error.localizedDescription }
            }
            .confirmationDialog("确认用备份替换本机记录？",isPresented:Binding(get:{selected != nil},set:{if !$0 {selected = nil}}),titleVisibility:.visible) {
                if let url = selected {
                    Button("校验并恢复",role:.destructive) {
                        store.restore(url) { refresh(); store.message = "已恢复，原记录保存在恢复前副本中。" }
                    }
                }
            }
    }
    func refresh() {
        do { copies = try store.vault.copies() } catch { store.message = error.localizedDescription }
    }
    func export(_ type: UTType) {
        working = true
        let v = store.vault, j = store.journal
        Task {
            defer { working = false }
            do {
                let bytes = try await Task.detached {
                    if type == .data { return try v.backup(j) }
                    if type == .json { return try JSONEncoder().encode(j) }
                    return j.csv
                }.value
                kind = type
                file = ExportFile(bytes)
                showing = true
            } catch { store.message = error.localizedDescription }
        }
    }
}
