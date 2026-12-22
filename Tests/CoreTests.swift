import XCTest
@testable import VitaCore

final class CoreTests: XCTestCase {
    var dir: URL!
    var vault: Vault!
    var food: Food!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        vault = Vault(root:dir)
        let url = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Vita/Resources/Foods.json")
        let list = try JSONDecoder().decode([Food].self, from:Data(contentsOf:url))
        XCTAssertEqual(Set(list.map(\.id)).count,98)
        XCTAssertEqual(Nutrient.all.count,28)
        food = try XCTUnwrap(list.first { $0.matches("白米饭",exact:true) })
        XCTAssertEqual(food.id,"169757")
    }
    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath:dir.path) { try FileManager.default.removeItem(at:dir) }
    }
    func testUnitsAndMissing() {
        var item = Portion(food,150)
        item.convert(to:"两")
        XCTAssertEqual(item.count,3)
        XCTAssertEqual(item.amount("1008"),195)
        item.convert(to:"碗")
        item.count = 2
        XCTAssertEqual(item.amount("1008"),390)
        XCTAssertNil([item].total("1100").value)
        var other = item
        other.food.values["1100"] = 0
        XCTAssertTrue([item,other].total("1100").partial)
        XCTAssertEqual([other].total("1100").value,0)
    }
    func testDaysEditsAndRestart() throws {
        var j = try vault.open()
        XCTAssertFalse(j.onboarded)
        j.onboarded = true
        j.profile.goals["1008"] = 2100
        var meal = Meal()
        meal.items = [Portion(food)]
        j.put(meal)
        j.put(meal)
        XCTAssertEqual(j.meals.count,1)
        meal.id = UUID()
        j.put(meal)
        XCTAssertEqual(j.on(Date()).flatMap(\.items).total("1008").value,260)
        meal.date = Date().addingTimeInterval(-36*3600)
        j.put(meal)
        XCTAssertEqual(j.on(Date()).count,1)
        j.meals.removeFirst()
        try vault.save(j)
        let next = try vault.open()
        XCTAssertTrue(next.onboarded)
        XCTAssertEqual(next.profile.target("1008"),2100)
        XCTAssertTrue(next.on(Date()).isEmpty)
        XCTAssertEqual(next.meals.count,1)
    }
    func testRecoveryAndMigration() throws {
        var j = try vault.open()
        var meal = Meal()
        meal.items = [Portion(food)]
        meal.photo = try vault.addPhoto(Data([1,2,3]))
        j.put(meal)
        let valid = try vault.backup(j)
        let empty = Journal()
        XCTAssertThrowsError(try vault.restore(valid.dropLast(),current:empty))
        XCTAssertTrue(try vault.open().meals.isEmpty)
        _ = try vault.restore(valid,current:empty)
        XCTAssertEqual(try vault.open().meals,[meal])
        XCTAssertEqual(try vault.photo(meal.photo!),Data([1,2,3]))
        let snapshot = try XCTUnwrap(vault.copies().first)
        XCTAssertTrue(try vault.restore(Data(contentsOf:snapshot),current:j).meals.isEmpty)
        let database = dir.appendingPathComponent("journal.vita")
        try Envelope.wrap([meal],version:0).write(to:database)
        XCTAssertEqual(try vault.open().meals,[meal])
        for bad in [Data([3]),try Envelope.wrap(j,version:9)] {
            try bad.write(to:database)
            XCTAssertThrowsError(try vault.open())
            XCTAssertEqual(try Data(contentsOf:database),bad)
        }
    }
}
