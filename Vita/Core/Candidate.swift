import Foundation

struct Candidate: Codable, Identifiable {
    var id: String { name + method }
    let name: String
    let foodID: String
    let grams: Double?
    let method: String
    let uncertainty: String

    func portion(in foods: [Food]) -> Portion? {
        guard let food = foods.first(where: { $0.id == foodID }) else { return nil }
        var item = Portion(food, grams ?? 0)
        item.title = name
        item.note = method + " · " + uncertainty
        return item
    }
    static func parse(_ data: Data) throws -> [Candidate] {
        struct Output: Decodable { var items: [Candidate] }
        let list = try JSONDecoder().decode(Output.self, from:data).items
        guard (1...40).contains(list.count), list.allSatisfy({
            !$0.name.isEmpty && $0.name.count < 100 && ($0.grams == nil || (0.1...20000).contains($0.grams!))
        }) else { throw VitaError("没能可靠地识别食物，请换个角度或手动添加。") }
        return list
    }
}
