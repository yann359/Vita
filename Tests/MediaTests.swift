import XCTest
@testable import VitaCore

final class MediaTests: XCTestCase {
    func testPhotoSharingAndRecovery() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let vault = Vault(root:folder)
        defer { try? FileManager.default.removeItem(at:folder) }
        var j = try vault.open()
        let payload = Data([1,2,3,4])
        let key = try vault.addPhoto(payload)
        var meal = Meal()
        meal.items = [Portion(Food(name:"食物",values:["1008":100]))]
        meal.photo = key
        j.put(meal)
        meal.id = UUID()
        j.put(meal)
        try vault.save(j)
        let full = try vault.backup(j)
        var remaining = j
        remaining.meals.removeFirst()
        try vault.save(remaining)
        vault.removeUnusedPhotos(previous:j,current:remaining)
        XCTAssertEqual(try vault.photo(key),payload)
        try vault.save(Journal())
        vault.removeUnusedPhotos(previous:remaining,current:Journal())
        XCTAssertThrowsError(try vault.photo(key))
        _ = try vault.restore(full,current:Journal())
        XCTAssertEqual(try vault.photo(key),payload)
        XCTAssertEqual(try vault.open().meals.count,2)
    }
}
