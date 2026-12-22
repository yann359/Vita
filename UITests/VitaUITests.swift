import XCTest

final class VitaUITests: XCTestCase {
    @MainActor func testFirstLaunchAndRecord() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
        app.launch()
        let begin = app.buttons["先体验，使用通用参考值"].firstMatch
        XCTAssertTrue(begin.waitForExistence(timeout:30),app.debugDescription)
        let welcome = XCTAttachment(screenshot:app.screenshot())
        welcome.name = "Vita-Welcome"
        welcome.lifetime = .keepAlways
        add(welcome)
        begin.tap()
        let camera = app.tabBars.buttons["拍照"].firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout:15),app.debugDescription)
        XCUIDevice.shared.appearance = .dark
        sleep(2)
        let today = XCTAttachment(screenshot:app.screenshot())
        today.name = "Vita-Today"
        today.lifetime = .keepAlways
        add(today)
        app.tabBars.buttons["饮食"].firstMatch.tap()
        let plus = app.buttons["添加"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout:8),app.debugDescription)
        plus.tap()
        let addFood = app.buttons["添加食物"].firstMatch
        XCTAssertTrue(addFood.waitForExistence(timeout:8),app.debugDescription)
        addFood.tap()
        let rice = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "米饭")).firstMatch
        XCTAssertTrue(rice.waitForExistence(timeout:8),app.debugDescription)
        rice.tap()
        app.buttons["保存"].firstMatch.tap()
        let record = app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "130 kcal")).firstMatch
        XCTAssertTrue(record.waitForExistence(timeout:8),app.debugDescription)
        app.terminate()
        app.launch()
        XCTAssertTrue(camera.waitForExistence(timeout:15),app.debugDescription)
        XCTAssertFalse(begin.exists)
    }
}
