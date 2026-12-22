import Foundation

struct Food: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var name = ""
    var aliases = [String]()
    var category = "自定义"
    var source = "个人录入"
    var values = [String: Double]() // USDA nutrient ID, per 100 g

    func matches(_ term: String, exact: Bool = false) -> Bool {
        ([name] + aliases).contains {
            exact ? $0.lowercased() == term.lowercased() : $0.localizedCaseInsensitiveContains(term)
        }
    }
}
struct Intake {
    let value: Double?
    let partial: Bool
    var display: String {
        guard let value else { return "未知" }
        return (partial ? "≥ " : "") + value.pretty
    }
}
extension Double {
    var pretty: String {
        if self > 0 && self < 0.01 { return "<0.01" }
        return formatted(.number.precision(.fractionLength(0...2)))
    }
}
struct Portion: Codable, Identifiable, Hashable {
    var id = UUID()
    var food: Food
    var title: String
    var unit = "克"
    var count: Double
    var gramsPerUnit = 1.0
    var note = ""
    var grams: Double { count * gramsPerUnit }

    init(_ food: Food, _ grams: Double = 100) {
        self.food = food
        self.title = food.name
        self.count = grams
    }
    mutating func convert(to newUnit: String) {
        let weight = grams
        unit = newUnit
        gramsPerUnit = newUnit == "克" ? 1 : newUnit == "两" ? 50 : max(weight, 1)
        count = weight / gramsPerUnit
    }
    func amount(_ key: String) -> Double? { food.values[key].map { $0 * grams / 100 } }
}
extension Array where Element == Portion {
    func total(_ key: String) -> Intake {
        let amounts = compactMap { $0.amount(key) }
        return Intake(value: amounts.isEmpty ? nil : amounts.reduce(0,+), partial: amounts.count != count)
    }
}
struct Meal: Codable, Identifiable, Hashable {
    static let slots = ["早餐","午餐","晚餐","加餐"]
    var id = UUID()
    var date = Date()
    var slot = slots[3]
    var items = [Portion]()
    var photo: String?
    var summary: String { items.map(\.title).joined(separator: "、") }
    init(date day: Date = Date()) {
        let cal = Calendar.current
        let now = Date()
        date = cal.date(bySettingHour: cal.component(.hour, from: now), minute: cal.component(.minute, from: now), second: 0, of: day) ?? day
        let h = cal.component(.hour, from: date)
        slot = Self.slots[h < 11 ? 0 : h < 15 ? 1 : h < 21 ? 2 : 3]
    }
}
struct Reading: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var value: Double
}
struct Profile: Codable {
    var sex = "未填写"
    var birth: Date?
    var height = 0.0
    var weight = 0.0
    var activity = 1.2
    var goal = "均衡营养"
    var diet = ""
    var allergy = ""
    var goals = [String: Double]()
    var model = "gpt-4.1-mini"
    var age: Int? {
        birth.flatMap { Calendar.current.dateComponents([.year], from: $0, to: Date()).year }
    }
    var estimate: Double? {
        guard let age, (19...78).contains(age), sex != "未填写",
              (120...230).contains(height), (35...300).contains(weight) else { return nil }
        let ree = 10 * weight + 6.25 * height - 5 * Double(age) + (sex == "男" ? 5 : -161)
        return (ree * activity).rounded()
    }
    func target(_ key: String) -> Double? {
        goals[key] ?? Nutrient.all.first { $0.id == key }?.daily
    }
}
struct Nutrient: Identifiable {
    let id: String
    let name: String
    let unit: String
    let daily: Double?
    let limit: Bool
    init(_ id: String, _ name: String, _ unit: String, _ daily: Double? = nil, limit: Bool = false) {
        self.id = id
        self.name = name
        self.unit = unit
        self.daily = daily
        self.limit = limit
    }
    // FDA Daily Values, not individualized RDA / AI / UL.
    static let all: [Nutrient] = [
        .init("1008","热量","kcal",2000), .init("1003","蛋白质","g",50),
        .init("1005","碳水化合物","g",275), .init("1004","脂肪","g",78),
        .init("1079","膳食纤维","g",28), .init("2000","总糖","g"),
        .init("1258","饱和脂肪","g",20,limit:true), .init("1253","胆固醇","mg",300,limit:true),
        .init("1106","维生素 A","μg RAE",900), .init("1165","维生素 B1","mg",1.2),
        .init("1166","维生素 B2","mg",1.3), .init("1175","维生素 B6","mg",1.7),
        .init("1178","维生素 B12","μg",2.4), .init("1162","维生素 C","mg",90),
        .init("1114","维生素 D","μg",20), .init("1109","维生素 E","mg",15),
        .init("1185","维生素 K₁","μg",120), .init("1190","叶酸","μg DFE",400),
        .init("1087","钙","mg",1300), .init("1089","铁","mg",18), .init("1095","锌","mg",11),
        .init("1090","镁","mg",420), .init("1092","钾","mg",4700), .init("1093","钠","mg",2300,limit:true),
        .init("1091","磷","mg",1250), .init("1103","硒","μg",55), .init("1098","铜","mg",0.9),
        .init("1100","碘","μg",150)
    ]
    var reference: String {
        switch id {
        case "1162": return "19–50 岁 · 推荐量 RDA 男 90 / 女 75 mg，耐受上限 UL 2000 mg"
        case "1087": return "19–50 岁 · 推荐量 RDA 1000 mg，耐受上限 UL 2500 mg"
        case "1185": return "19–50 岁 · 维生素 K 适宜量 AI 男 120 / 女 90 μg。本库仅统计 K₁。"
        case "1089": return "19–50 岁 · 推荐量 RDA 男 8 / 女 18 mg，耐受上限 UL 45 mg"
        default: return "每日参考值 DV 用于比较食品标签，与推荐量 RDA、适宜量 AI 和耐受上限 UL 含义不同。"
        }
    }
}
struct Journal: Codable {
    var onboarded = false
    var profile = Profile()
    var meals = [Meal]()
    var water = [Reading]()
    var weights = [Reading]()
    var custom = [Food]()
    var favorites = [Food]()

    func on(_ day: Date) -> [Meal] {
        meals.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }
    mutating func put(_ meal: Meal) {
        if let index = meals.firstIndex(where: { $0.id == meal.id }) { meals[index] = meal }
        else { meals.append(meal) }
    }
    func validate() throws {
        let foods = custom + favorites + meals.flatMap(\.items).map(\.food)
        guard meals.compactMap(\.photo).allSatisfy({ $0.count == 64 && $0.allSatisfy(\.isHexDigit) }),
              Set(meals.map(\.id)).count == meals.count,
              Set(custom.map(\.id)).count == custom.count,
              Set(favorites.map(\.id)).count == favorites.count,
              Set(water.map(\.id)).count == water.count, Set(weights.map(\.id)).count == weights.count,
              meals.allSatisfy({ meal in
                  !meal.items.isEmpty && Meal.slots.contains(meal.slot) &&
                  Set(meal.items.map(\.id)).count == meal.items.count &&
                  meal.items.allSatisfy { (0.001...100000).contains($0.grams) && $0.count > 0 && $0.gramsPerUnit > 0 && !$0.title.isEmpty }
              }), foods.allSatisfy({ !$0.name.isEmpty && !$0.values.isEmpty && $0.values.values.allSatisfy { (0...1e9).contains($0) } }),
              water.allSatisfy({ (0.01...100000).contains($0.value) }),
              weights.allSatisfy({ (0.01...700).contains($0.value) }),
              (0...700).contains(profile.weight), (0...300).contains(profile.height),
              [1.2,1.375,1.55,1.725].contains(profile.activity),
              profile.goals.values.allSatisfy({ (0.01...1e8).contains($0) })
        else { throw VitaError("记录包含无效数据，请检查食物、重量和目标。") }
    }
}
struct VitaError: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}
