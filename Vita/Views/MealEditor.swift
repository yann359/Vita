import SwiftUI

struct MealEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var meal: Meal
    var image: Data? = nil
    @State var pending: [Candidate] = []
    var saved: () -> Void = {}
    @State private var choosing = false
    @State private var replacement: UUID?
    @State private var match: Int?
    @State private var query = ""
    @State private var submitted = false
    @State private var visible = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let image, let photo = UIImage(data:image) {
                        Image(uiImage:photo).resizable().scaledToFill().frame(height:158).clipped()
                    } else if let name = meal.photo { SavedPhoto(name:name,height:158) }
                    DatePicker("时间",selection:$meal.date,in:...Date())
                    Picker("餐次",selection:$meal.slot) {
                        ForEach(Meal.slots,id:\.self) { Text($0) }
                    }.pickerStyle(.segmented)
                } footer: { Text("识别、份量和营养均为估算。请核对生熟、可食重量、过敏原和隐含用油。未确认前不会记入。") }
                if !pending.isEmpty {
                    Section("未匹配到食物库 · 请匹配或移除") {
                        ForEach(pending.indices,id:\.self) { i in
                            let p = pending[i]
                            Button("\(p.name) · \(p.grams?.pretty ?? "未知") g\n\(p.method) · \(p.uncertainty)") { match = i; open() }
                                .swipeActions { Button("移除",role:.destructive) { pending.remove(at:i) } }
                        }
                    }
                }
                ForEach($meal.items) { $item in
                    PortionForm(item:$item,replace:{ replacement = item.id; open() },
                                remove:{ meal.items.removeAll { $0.id == item.id } })
                        .opacity(visible ? 1 : 0)
                        .animation(.easeOut(duration:0.25).delay(Double(min(meal.items.firstIndex(where:{$0.id == item.id}) ?? 0,5))*0.05),value:visible)
                }
                Section {
                    Button("添加食物",systemImage:"plus.circle") { open() }
                    Button("添加油与调味料",systemImage:"drop") { open("油与调味") }
                }
                Section("整餐营养") { NutrientRows(items:meal.items) }
            }
            .onAppear { visible = true }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("确认饮食").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button(image == nil ? "取消" : "返回照片") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存") {
                        submitted = true
                        let snapshot = meal
                        store.change(photo:image,{ j,name in
                            var record = snapshot
                            if let name { record.photo = name }
                            j.put(record)
                        }) {
                            store.day = snapshot.date
                            dismiss()
                            saved()
                        }
                    }.disabled(store.busy || submitted || !pending.isEmpty || meal.items.isEmpty ||
                               meal.items.contains { $0.grams <= 0 || $0.title.isEmpty })
                }
            }
            .onChange(of:store.busy) { _,busy in if !busy && store.message != nil { submitted = false } }
            .interactiveDismissDisabled(store.busy)
            .safeAreaInset(edge:.bottom) {
                HStack {
                    Text("本餐估算")
                    Spacer()
                    Text(meal.items.total("1008").display + " kcal").bold().contentTransition(.numericText())
                        .animation(.snappy,value:meal.items)
                }.padding().glassEffect().padding(.horizontal)
            }
            .sheet(isPresented:$choosing,onDismiss:{ replacement = nil; match = nil }) {
                FoodPicker(search:query) { food in
                    if let id = replacement, let i = meal.items.firstIndex(where:{$0.id == id}) {
                        meal.items[i].food = food
                        meal.items[i].title = food.name
                        meal.items[i].note = ""
                    } else if let i = match {
                        let p = pending.remove(at:i)
                        var part = Portion(food,p.grams ?? 0)
                        part.title = p.name
                        part.note = p.method + " · " + p.uncertainty
                        meal.items.append(part)
                    } else { meal.items.append(Portion(food,food.category == "油与调味" ? 0 : 100)) }
                    choosing = false
                }.errors(store)
            }
        }
    }
    func open(_ filter:String = "") { query = filter; choosing = true }
}
struct PortionForm: View {
    @Binding var item: Portion
    var replace: () -> Void
    var remove: () -> Void
    var body: some View {
        Section {
            TextField("食物名称",text:$item.title).font(.headline)
            Button("匹配食材 · \(item.food.name)",action:replace)
            if !item.note.isEmpty { Text(item.note).font(.footnote).foregroundStyle(.secondary) }
            Picker("单位",selection:Binding(get:{ item.unit },set:{ item.convert(to:$0) })) {
                ForEach(["克","两","份","碗","个","杯","勺"],id:\.self) { Text($0) }
            }
            NumberEntry(label:item.unit == "克" ? "可食重量（克）" : "数量（\(item.unit)）",value:$item.count)
            if !["克","两"].contains(item.unit) { NumberEntry(label:"每\(item.unit)克数",value:$item.gramsPerUnit) }
            LabeledContent("\(item.grams.pretty) g",value:"\(item.amount("1008")?.pretty ?? "未知") kcal")
            DisclosureGroup("营养与来源 · \(item.food.category)") {
                Text(item.food.source).font(.caption)
                if Int(item.food.id) != nil {
                    Link("USDA FDC #\(item.food.id)",destination:URL(string:"https://fdc.nal.usda.gov/food-details/\(item.food.id)/nutrients")!)
                }
                NutrientRows(items:[item])
            }
            Button("移除",role:.destructive,action:remove)
        } footer: { Text("修改名称只更改显示文字。食物种类有误时，请点“匹配食材”更换营养来源。") }
    }
}
struct NumberEntry: View {
    let label: String
    @Binding var value: Double
    var body: some View {
        LabeledContent(label) {
            TextField("请输入",value:$value,format:.number.grouping(.never))
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                .accessibilityLabel(label)
        }
    }
}
struct NutrientRows: View {
    var items: [Portion]
    var body: some View {
        ForEach(Nutrient.all) { n in
            LabeledContent(n.name,value:items.total(n.id).display + " " + n.unit)
        }
        if items.contains(where:{$0.food.values.count < Nutrient.all.count}) {
            Text("≥ 仅合计有数据的部分，空缺不会按零计算。").font(.caption).foregroundStyle(.secondary)
        }
    }
}
struct FoodPicker: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var search: String
    let select: (Food) -> Void
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("自定义食物") { CustomFood(select:select) }
                if !store.journal.favorites.isEmpty && search.isEmpty {
                    Section("常吃") { rows(store.journal.favorites) }
                }
                Section("每 100 克 · USDA SR Legacy / 个人录入") {
                    rows((store.journal.custom + store.foods).filter {
                        search.isEmpty || $0.matches(search) || $0.category.contains(search)
                    })
                }
            }.searchable(text:$search,prompt:"名称、别名或类别")
                .navigationTitle("选择食物")
                .toolbar { Button("取消") { dismiss() } }
        }
    }
    func rows(_ foods:[Food]) -> some View {
        ForEach(foods) { f in
            HStack {
                Button { select(f) } label: {
                    VStack(alignment:.leading) {
                        Text(f.name)
                        Text("\(f.category) · \(f.values["1008"]?.pretty ?? "未知") kcal").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                }
                let fav = store.journal.favorites.contains { $0.id == f.id }
                Button(fav ? "取消收藏" : "收藏",systemImage:fav ? "star.fill" : "star") {
                    store.change { j,_ in
                        if fav { j.favorites.removeAll { $0.id == f.id } } else { j.favorites.append(f) }
                    }
                }.labelStyle(.iconOnly)
            }.buttonStyle(.borderless)
        }
    }
}
struct CustomFood: View {
    @EnvironmentObject var store: Store
    @State var food = Food()
    let select: (Food) -> Void
    var body: some View {
        Form {
            TextField("食物名称",text:$food.name)
            Section("每 100 克 · 未知请留空") {
                ForEach(Nutrient.all) { n in
                    LabeledContent("\(n.name) (\(n.unit))") {
                        TextField("未知",value:$food.values[n.id],format:.number)
                            .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                    }
                }
            }
        }.navigationTitle("新食物").scrollDismissesKeyboard(.interactively)
            .toolbar {
                Button("存入并选用") {
                    store.change({ j,_ in j.custom.append(food) }) { select(food) }
                }.disabled(store.busy || food.name.isEmpty || food.values.isEmpty)
            }
    }
}
struct SavedPhoto: View {
    @EnvironmentObject var store: Store
    let name: String
    let height: CGFloat
    @State var image: UIImage?
    @State var failed = false
    var body: some View {
        Group {
            if let image { Image(uiImage:image).resizable().scaledToFill() }
            else { Image(systemName:failed ? "exclamationmark.triangle" : "photo").foregroundStyle(.secondary) }
        }.frame(maxWidth:.infinity).frame(height:height).clipped()
            .task(id:name) {
                let vault = store.vault
                let side = height > 100 ? 1280 : 240
                do {
                    let cg = try await Task.detached { try Photo.decode(vault.photo(name),side:side) }.value
                    image = UIImage(cgImage:cg)
                } catch { failed = true }
            }
    }
}
