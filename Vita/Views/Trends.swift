import SwiftUI
import Charts

struct Overview: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let items = store.journal.on(store.day).flatMap(\.items)
        List {
            Text(store.day,format:.dateTime.year().month().day())
            ForEach(Nutrient.all) { n in
                NavigationLink { NutrientDetail(n:n) } label: {
                    LabeledContent(n.name,value:items.total(n.id).display + " " + n.unit)
                }
            }
            Text("≥ 仅合计已知部分，未知不作零处理。").font(.caption)
        }.navigationTitle("营养概览")
    }
}
struct NutrientDetail: View {
    @EnvironmentObject var store: Store
    let n: Nutrient
    var body: some View {
        let items = store.journal.on(store.day).flatMap(\.items)
        let intake = items.total(n.id)
        List {
            Section(store.day.formatted(date:.long,time:.omitted)) {
                LabeledContent("摄入",value:intake.display + " " + n.unit)
                if let target = store.journal.profile.target(n.id) {
                    let label = store.journal.profile.goals[n.id] == nil ? "每日参考" : "个人设置"
                    LabeledContent(label + (n.limit ? " · 限制项" : ""),value:target.pretty + " " + n.unit)
                    if let v = intake.value, !intake.partial {
                        LabeledContent("占参考值",value:(100*v/target).rounded().pretty+"%")
                    } else { Text("数据不足，暂不计算比例。") }
                } else { Text("未设参考值") }
                Text(n.reference).font(.footnote).foregroundStyle(.secondary)
            }
            Section("截至所选日期 · 七天") {
                HistoryChart(metric:n,start:Calendar.current.date(byAdding:.day,value:-6,to:store.day)!,end:store.day)
            }
            Section("本日主要来源") {
                let known = items.filter { $0.amount(n.id) != nil }.sorted { $0.amount(n.id)! > $1.amount(n.id)! }
                if known.isEmpty { Text("还没有可用数据") }
                ForEach(known.prefix(6)) { p in LabeledContent(p.title,value:(p.amount(n.id)?.pretty ?? "未知")+" "+n.unit) }
            }
            Section("常见来源 · 每 100 g，非建议份量") {
                let foods = store.foods.filter { ($0.values[n.id] ?? 0) > 0 }.sorted { $0.values[n.id]! > $1.values[n.id]! }
                if foods.isEmpty { Text("食物库暂无该项数据") }
                ForEach(foods.prefix(5)) { f in LabeledContent(f.name,value:f.values[n.id]!.pretty+" "+n.unit) }
            }
        }.navigationTitle(n.name)
    }
}
struct Trends: View {
    @State var period = 7
    @State var start = Calendar.current.date(byAdding:.month,value:-1,to:Date())!
    @State var end = Date()
    @State var key = "1008"
    let metrics = [Nutrient("water","饮水","ml"),Nutrient("weight","体重","kg")] + Nutrient.all
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("时段",selection:$period) {
                        Text("7 天").tag(7)
                        Text("30 天").tag(30)
                        Text("3 个月").tag(90)
                        Text("自定义").tag(0)
                    }.pickerStyle(.segmented)
                    if period == 0 {
                        DatePicker("开始",selection:$start,in:...end,displayedComponents:.date)
                        DatePicker("结束",selection:$end,in:start...Date(),displayedComponents:.date)
                    }
                    Picker("指标",selection:$key) {
                        ForEach(metrics) { Text($0.name).tag($0.id) }
                    }
                    let from = Calendar.current.date(byAdding:period == 90 ? .month : .day,value:period == 90 ? -3 : 1-period,to:Date())!
                    if let metric = metrics.first(where:{$0.id == key}) {
                        HistoryChart(metric:metric,start:period == 0 ? start : from,end:period == 0 ? end : Date())
                            .id(key + String(period)).transition(.opacity)
                    }
                } footer: {
                    Text("滑动图表查看日期和数值。体重使用当天最后一条，饮水按天合计。未记录或营养数据不完整的日期留空。")
                }
            }.navigationTitle("趋势").animation(.snappy,value:key).animation(.snappy,value:period)
        }
    }
}
struct Point: Identifiable {
    var id: Date
    var value: Double
}
struct HistoryChart: View {
    @EnvironmentObject var store: Store
    let metric: Nutrient
    let start: Date
    let end: Date
    @State var selection: Date?
    let cal = Calendar.current
    var points: [Point] {
        let j = store.journal
        var values = [Date:Double]()
        if ["weight","water"].contains(metric.id) {
            let weight = metric.id == "weight"
            for r in (weight ? j.weights : j.water).sorted(by:{$0.date < $1.date}) {
                let d = cal.startOfDay(for:r.date)
                values[d] = weight ? r.value : (values[d] ?? 0) + r.value
            }
        } else {
            for (d,group) in Dictionary(grouping:j.meals,by:{ cal.startOfDay(for:$0.date) }) {
                let total = group.flatMap(\.items).total(metric.id)
                if !total.partial { values[d] = total.value }
            }
        }
        return values.filter { $0.key >= cal.startOfDay(for:start) && $0.key <= end }
            .map { Point(id:$0.key,value:$0.value) }.sorted { $0.id < $1.id }
    }
    var body: some View {
        let data = points
        let day = selection.map { cal.startOfDay(for:$0) }
        let chosen = day == nil ? data.last : data.first { $0.id == day }
        VStack(alignment:.leading,spacing:16) {
            if let d = day ?? chosen?.id {
                Text(d,format:.dateTime.year().month().day()).font(.caption).foregroundStyle(.secondary)
            }
            Text(chosen.map { $0.value.pretty + " " + metric.unit } ?? "暂无完整数据")
                .font(.title2.bold()).contentTransition(.numericText())
            if !data.isEmpty {
                Chart {
                    ForEach(data) { p in
                        BarMark(x:.value("日期",p.id,unit:.day),y:.value(metric.name,p.value))
                            .foregroundStyle(metric.color.opacity(chosen?.id == p.id ? 1 : 0.48)).cornerRadius(5)
                    }
                    if let day { RuleMark(x:.value("选中",day,unit:.day)).foregroundStyle(.secondary.opacity(0.4)) }
                }.chartXScale(domain:cal.startOfDay(for:start)...cal.date(byAdding:.day,value:1,to:cal.startOfDay(for:end))!)
                    .chartXSelection(value:$selection).frame(height:220)
                    .sensoryFeedback(.selection,trigger:day)
            }
        }.padding(.vertical).onChange(of:start) { old,new in if !cal.isDate(old,inSameDayAs:new) { selection = nil } }
    }
}
