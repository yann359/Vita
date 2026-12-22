import SwiftUI

extension Nutrient {
    var color: Color {
        switch id {
        case "1003": .blue
        case "1005": .orange
        case "1004": .pink
        case "1079": .indigo
        default: .lagoon
        }
    }
}
struct Dashboard: View {
    @EnvironmentObject var store: Store
    @State var draft: Meal?
    @State var drink = false
    @Namespace var zoom
    var greeting: String {
        let h = Calendar.current.component(.hour,from:Date())
        return h < 6 ? "夜深了" : h < 11 ? "早上好" : h < 14 ? "中午好" : h < 18 ? "下午好" : "晚上好"
    }
    var body: some View {
        NavigationStack {
            let meals = store.journal.on(store.day)
            let items = meals.flatMap(\.items)
            List {
                Section {
                    VStack(alignment:.leading,spacing:14) {
                        Text(store.day,format:.dateTime.month().day().weekday(.wide))
                            .font(.headline).foregroundStyle(.secondary)
                        DayStrip(day:$store.day)
                    }.padding(.top,6)
                    EnergyRing(total:items.total("1008"),goal:store.journal.profile.target("1008") ?? 2000)
                    if meals.isEmpty {
                        ViewThatFits(in:.horizontal) {
                            HStack(spacing:18) { firstActions }
                            VStack(spacing:14) { firstActions }
                        }.frame(maxWidth:.infinity).padding(.bottom,6)
                    }
                    ForEach(Nutrient.all.dropFirst().prefix(4)) { n in
                        NavigationLink { NutrientDetail(n:n) } label: {
                            MacroBar(n:n,total:items.total(n.id),goal:store.journal.profile.target(n.id)!)
                        }
                    }
                    NavigationLink("全部营养素") { Overview() }
                }.listRowSeparator(.hidden)
                Section {
                    Button { drink = true } label: {
                        let ml = store.journal.water.filter { Calendar.current.isDate($0.date,inSameDayAs:store.day) }.reduce(0) { $0+$1.value }
                        HStack {
                            Label("饮水",systemImage:"drop.fill").foregroundStyle(.blue)
                            Spacer()
                            Text(ml > 0 ? "\(ml.pretty) ml" : "添加记录")
                            Image(systemName:"plus.circle.fill")
                        }
                    }
                }
                Section("饮食时间线") {
                    ForEach(Meal.slots,id:\.self) { slot in
                        let group = meals.filter { $0.slot == slot }
                        Button {
                            var m = Meal(date:store.day)
                            m.slot = slot
                            draft = m
                        } label: { HStack { Text(slot).bold(); Spacer(); Image(systemName:"plus") } }
                        ForEach(group) { meal in MealLink(meal:meal,zoom:zoom) }
                    }
                }
                Section("记录提示") {
                    Text(hint(items)).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(greeting)
            .toolbar {
                ToolbarItem(placement:.topBarTrailing) {
                    Button("我的",systemImage:"person.crop.circle") { store.tab = 4 }
                }
            }
            .sheet(item:$draft) { m in MealEditor(meal:m).errors(store) }
            .sheet(isPresented:$drink) { ReadingForm(weight:false).errors(store) }
        }
    }
    @ViewBuilder var firstActions: some View {
        Button("拍照记录",systemImage:"camera.fill") { store.capture = true }
            .buttonStyle(.glassProminent).controlSize(.large)
        Button("手动记录") { draft = Meal(date:store.day) }.buttonStyle(.borderless)
    }
    func hint(_ items:[Portion]) -> String {
        guard !items.isEmpty else { return "饮食和饮水会按所选日期汇总。别忘了记录零食和饮料。" }
        if items.total("1008").partial || items.total("1079").partial { return "部分热量或纤维数据未知，当前只汇总已知部分，暂不比较进度。" }
        if let f = items.total("1079").value, let target = store.journal.profile.target("1079"), f < target {
            return "已记录纤维 \(f.pretty) g，低于所设参考值。可以查看蔬菜、豆类和全谷物的纤维含量。单日记录不能判断营养缺乏。"
        }
        return "外食中的油、酱汁和盐不容易从照片判断，可在餐次中补记。"
    }
}
struct DayStrip: View {
    @Binding var day: Date
    @Environment(\.dynamicTypeSize) var textSize
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing:8) {
                    ForEach(-30...0,id:\.self) { offset in
                        let d = Calendar.current.date(byAdding:.day,value:offset,to:Date())!
                        let selected = Calendar.current.isDate(day,inSameDayAs:d)
                        Button { withAnimation(.snappy) { day = d } } label: {
                            VStack(spacing:6) {
                                Text(d,format:.dateTime.weekday(.narrow)).font(.caption)
                                Text(String(Calendar.current.component(.day,from:d))).font(.headline)
                            }.frame(minHeight:62)
                                .containerRelativeFrame(.horizontal,count:textSize.isAccessibilitySize ? 3 : 7,spacing:8)
                                .foregroundStyle(selected ? Color(uiColor:.systemBackground) : Color.primary)
                                .background(selected ? Color.lagoon : .clear,in:Capsule())
                            }.id(offset).buttonStyle(.plain).accessibilityLabel(Text(d,format:.dateTime.month().day().weekday()))
                    }
                }.scrollTargetLayout()
            }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned).onAppear {
                let diff = Calendar.current.dateComponents([.day],from:Calendar.current.startOfDay(for:Date()),
                                                          to:Calendar.current.startOfDay(for:day)).day ?? 0
                proxy.scrollTo(max(-30,min(0,diff)),anchor:.center)
            }
        }
    }
}
struct EnergyRing: View {
    let total: Intake
    let goal: Double
    @State var shown = false
    @ScaledMetric var diameter = 216.0
    var ratio: Double { (total.value ?? 0) / goal }
    var body: some View {
        VStack(spacing:14) {
            ZStack {
                Circle().stroke(Color.lagoon.opacity(0.11),lineWidth:17)
                Circle().trim(from:0,to:shown ? min(1,ratio) : 0)
                    .stroke(AngularGradient(colors:[.mint,.lagoon,.mint],center:.center),style:StrokeStyle(lineWidth:17,lineCap:.round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(duration:0.85,bounce:0.08),value:shown ? ratio : 0)
                VStack(spacing:4) {
                    Text("摄入 · kcal").font(.subheadline).foregroundStyle(.secondary)
                    Text(total.value == nil ? "—" : total.display)
                        .font(.system(.largeTitle,design:.rounded,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                    Text("目标 \(goal.pretty)").font(.subheadline)
                }.padding(24)
            }.aspectRatio(1,contentMode:.fit).frame(maxWidth:diameter).padding(12)
            if let v = total.value, !total.partial {
                Text("\((ratio*100).rounded().pretty)%  ·  \(v > goal ? "超过参考" : "剩余") \(abs(goal-v).pretty) kcal")
                    .font(.callout.weight(.medium)).foregroundStyle(Color.lagoon)
            } else { Text(total.partial ? "数据不全，仅显示已知热量" : "从一张餐盘照开始").font(.callout).foregroundStyle(.secondary) }
        }.frame(maxWidth:.infinity).onAppear { shown = true }
    }
}
struct MacroBar: View {
    var n: Nutrient
    var total: Intake
    var goal: Double
    @State var started = false
    var body: some View {
        VStack(spacing:9) {
            LabeledContent(n.name,value:"\(total.display) / \(goal.pretty) \(n.unit)").font(.subheadline)
            ProgressView(value:started ? min(1,(total.value ?? 0)/goal) : 0)
                .tint(n.color).animation(.smooth,value:started ? total.value : nil)
        }.padding(.vertical,4).onAppear { started = true }
    }
}
struct MealLog: View {
    @EnvironmentObject var store: Store
    @State var search = ""
    @State var slot = "全部"
    @State var draft: Meal?
    @State var reading: Bool?
    @Namespace var zoom
    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    DatePicker("日期",selection:$store.day,in:...Date(),displayedComponents:.date).datePickerStyle(.graphical)
                }
                Picker("餐次",selection:$slot) { ForEach(["全部"] + Meal.slots,id:\.self) { Text($0) } }.pickerStyle(.segmented)
                let meals = search.isEmpty ? store.journal.on(store.day) : store.journal.meals.filter {
                    $0.summary.localizedCaseInsensitiveContains(search) || $0.items.contains { $0.food.matches(search) }
                }.sorted { $0.date > $1.date }
                let matches = meals.filter { slot == "全部" || slot == $0.slot }
                if matches.isEmpty { Text("这里还没有匹配的记录").foregroundStyle(.secondary) }
                ForEach(matches) { m in MealLink(meal:m,zoom:zoom) }
                if search.isEmpty {
                    Section("身体记录") {
                        Button("记录饮水",systemImage:"drop") { reading = false }
                        Button("记录体重",systemImage:"scalemass") { reading = true }
                        readings(store.journal.water,false)
                        readings(store.journal.weights,true)
                    }
                }
            }.navigationTitle("饮食").searchable(text:$search,prompt:"搜索所有日期的食物")
                .toolbar { Button("添加",systemImage:"plus") { draft = Meal(date:store.day) } }
                .sheet(item:$draft) { MealEditor(meal:$0).errors(store) }
                .sheet(isPresented:Binding(get:{reading != nil},set:{if !$0 { reading = nil }})) {
                    ReadingForm(weight:reading ?? false).errors(store)
                }
        }
    }
    func readings(_ list:[Reading],_ weight:Bool) -> some View {
        ForEach(list.filter { Calendar.current.isDate($0.date,inSameDayAs:store.day) }) { r in
            LabeledContent(weight ? "体重" : "饮水",value:r.value.pretty + (weight ? " kg" : " ml"))
                .swipeActions {
                    Button("删除",role:.destructive) {
                        store.change { j,_ in
                            if weight {
                                j.weights.removeAll { $0.id == r.id }
                                j.profile.weight = j.weights.sorted { $0.date < $1.date }.last?.value ?? 0
                            }
                            else { j.water.removeAll { $0.id == r.id } }
                        }
                    }
                }
        }
    }
}
struct MealLink: View {
    var meal: Meal
    var zoom: Namespace.ID
    var body: some View {
        NavigationLink {
            MealDetail(id:meal.id).navigationTransition(.zoom(sourceID:meal.id,in:zoom))
        } label: {
            HStack(spacing:12) {
                if let photo = meal.photo {
                    SavedPhoto(name:photo,height:60).frame(width:60).clipShape(.rect(cornerRadius:14))
                }
                VStack(alignment:.leading,spacing:5) {
                    Text(meal.summary).lineLimit(2)
                    Text("\(meal.date.formatted(date:.abbreviated,time:.shortened)) · \(meal.slot)").font(.caption).foregroundStyle(.secondary)
                    Text(meal.items.total("1008").display + " kcal").font(.footnote.bold()).foregroundStyle(Color.lagoon)
                }
            }.matchedTransitionSource(id:meal.id,in:zoom)
        }
    }
}
struct MealDetail: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var id: UUID
    @State var draft: Meal?
    @State var deleting = false
    var body: some View {
        if let m = store.journal.meals.first(where:{$0.id == id}) {
            List {
                if let name = m.photo { SavedPhoto(name:name,height:260) }
                Text(m.date,format:.dateTime.year().month().day().hour().minute())
                ForEach(m.items) { p in LabeledContent(p.title,value:"\(p.grams.pretty) g") }
                Button("再吃一次 · 记录到今天") {
                    var copy = Meal()
                    copy.items = m.items
                    draft = copy
                }
                Button("删除记录",role:.destructive) { deleting = true }
                Section("整餐营养") { NutrientRows(items:m.items) }
            }.navigationTitle(m.slot)
                .toolbar { Button("编辑") { draft = m } }
                .sheet(item:$draft) { MealEditor(meal:$0).errors(store) }
                .confirmationDialog("删除本次饮食？",isPresented:$deleting,titleVisibility:.visible) {
                    Button("删除",role:.destructive) { store.change({ j,_ in j.meals.removeAll { $0.id == id } }) { dismiss() } }
                }
        }
    }
}
struct ReadingForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let weight: Bool
    @State var value = 0.0
    var body: some View {
        NavigationStack {
            Form {
                Text(store.day,format:.dateTime.year().month().day())
                NumberEntry(label:weight ? "体重 kg" : "饮水 ml",value:$value)
                if !weight { HStack { ForEach([150,250,350,500],id:\.self) { ml in
                    Button("\(ml)") { value = Double(ml) }.buttonStyle(.bordered)
                } } }
            }.navigationTitle(weight ? "体重" : "饮水")
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("保存") {
                            let r = Reading(date:Meal(date:store.day).date,value:value)
                            store.change({ j,_ in
                                if weight { j.weights.append(r); j.profile.weight = j.weights.sorted { $0.date < $1.date }.last?.value ?? value }
                                else { j.water.append(r) }
                            }) { dismiss() }
                        }.disabled(value <= 0 || store.busy)
                    }
                }
        }.presentationDetents([.medium,.large])
    }
}
