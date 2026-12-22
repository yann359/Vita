import XCTest
@testable import VitaCore

final class RecognitionTests: XCTestCase {
    func testMultipleIngredientsAndUnmatched() throws {
        let json = """
        {"items":[{"name":"白米饭","foodID":"169757","grams":150,"method":"蒸","uncertainty":"估算","kcal":9999},
                  {"name":"混合菜","foodID":"invalid","grams":null,"method":"炒","uncertainty":"油量未知"}]}
        """
        let rice = Food(id:"169757",name:"米饭",values:["1008":130])
        let picks = try Candidate.parse(Data(json.utf8))
        XCTAssertEqual(picks.count,2)
        XCTAssertEqual(picks[0].portion(in:[rice])?.amount("1008"),195)
        XCTAssertNil(picks[1].portion(in:[rice]))
        XCTAssertThrowsError(try Candidate.parse(Data(json.replacingOccurrences(of:"150",with:"-1").utf8)))
        XCTAssertThrowsError(try Candidate.parse(Data(#"{"items":[]}"#.utf8)))
        XCTAssertThrowsError(try Candidate.parse(Data("Bad Gateway".utf8)))
    }
    func testIndividualGoalsAndCSV() throws {
        var journal = Journal()
        XCTAssertNil(journal.profile.estimate)
        journal.profile.birth = Calendar.current.date(byAdding:.year,value:-30,to:Date())
        journal.profile.sex = "女"
        journal.profile.height = 165
        journal.profile.weight = 60
        XCTAssertEqual(journal.profile.estimate,1584)
        var meal = Meal()
        meal.items = [Portion(Food(name:"=1+2",values:["1008":100]))]
        journal.put(meal)
        XCTAssertTrue(String(decoding:journal.csv,as:UTF8.self).contains("'=1+2"))
        journal.profile.goals["1008"] = -1
        XCTAssertThrowsError(try journal.validate())
    }
}
