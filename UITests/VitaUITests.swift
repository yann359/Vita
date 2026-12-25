import XCTest
import UIKit

final class VitaUITests: XCTestCase {
    @MainActor func testFirstLaunchAndRecord() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
        app.launch()
        let begin = app.buttons["先体验，使用通用参考值"].firstMatch
        XCTAssertTrue(begin.waitForExistence(timeout:30),app.debugDescription)
        begin.tap()
        let camera = app.tabBars.buttons["拍照"].firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout:15),app.debugDescription)
        XCTAssertTrue(app.buttons["拍照记录"].firstMatch.waitForExistence(timeout:10))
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

    // Sample the rendered page, not a stored theme setting. A stale presentation
    // preference can change the visible background without changing any settings.
    @MainActor private func isLight(_ app: XCUIApplication) throws -> Bool {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        let context = try XCTUnwrap(CGContext(data:nil,width:32,height:64,bitsPerComponent:8,
            bytesPerRow:32,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue))
        context.interpolationQuality = .high
        context.draw(image,in:CGRect(x:0,y:0,width:32,height:64))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to:UInt8.self)
        return (0..<2048).filter { pixels[$0] > 127 }.count > 1024
    }

    @MainActor func testReturnFromCamera() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
        app.launch()
        let begin = app.buttons["先体验，使用通用参考值"].firstMatch
        let camera = app.tabBars.buttons["拍照"].firstMatch
        XCTAssertTrue(begin.waitForExistence(timeout:5) || camera.waitForExistence(timeout:15))
        if begin.exists { begin.tap() }
        XCTAssertTrue(camera.waitForExistence(timeout:15))
        let light = try isLight(app)
        print("Vita appearance before camera: \(light ? "light" : "dark")")

        camera.tap()
        let close = app.buttons["关闭"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout:10),app.debugDescription)
        close.tap()
        XCTAssertTrue(camera.waitForExistence(timeout:10))
        XCTAssertTrue(app.tabBars.buttons["今日"].firstMatch.isSelected)
        XCTAssertEqual(try isLight(app),light)

        app.tabBars.buttons["饮食"].firstMatch.tap()
        XCTAssertTrue(app.buttons["添加"].firstMatch.waitForExistence(timeout:10))
        camera.tap()
        let album = app.buttons["相册"].firstMatch
        XCTAssertTrue(album.waitForExistence(timeout:10),app.debugDescription)
        album.tap()
        // The covered meal calendar is still in the accessibility tree. Wait for
        // an actual, tappable photo thumbnail rather than the first list cell.
        let bounds = app.frame
        func thumbnail(in node: any XCUIElementSnapshot) -> CGRect? {
            let frame = node.frame
            if [.cell, .image, .button].contains(node.elementType),
               frame.width >= 72, frame.width < bounds.width/2,
               abs(frame.width - frame.height) < 8, bounds.contains(frame) { return frame }
            for child in node.children {
                if let frame = thumbnail(in:child) { return frame }
            }
            return nil
        }
        // One snapshot per attempt avoids a separate UI automation round trip
        // for each of the hundreds of elements in Photos.
        var frame: CGRect?
        for _ in 0..<8 {
            sleep(1)
            frame = thumbnail(in:try app.snapshot())
            if frame != nil { break }
        }
        let photo = try XCTUnwrap(frame,app.debugDescription)
        app.coordinate(withNormalizedOffset:CGVector(dx:photo.midX/bounds.width,dy:photo.midY/bounds.height)).tap()
        // Both camera and library images go through prepare(), recognition and review.
        let crop = app.buttons["裁剪"].firstMatch
        let back = app.buttons["返回照片"].firstMatch
        for _ in 0..<50 {
            if back.exists || (crop.exists && crop.isHittable) { break }
            sleep(1)
        }
        if !back.exists { app.buttons["手动记录"].firstMatch.tap() }
        XCTAssertTrue(back.waitForExistence(timeout:10),app.debugDescription)
        XCTAssertEqual(try isLight(app),light)
        back.tap()
        XCTAssertTrue(crop.waitForExistence(timeout:10))
        close.tap()
        XCTAssertTrue(camera.waitForExistence(timeout:10))
        XCTAssertTrue(app.tabBars.buttons["饮食"].firstMatch.isSelected)
        XCTAssertEqual(try isLight(app),light)
        print("Vita camera appearance preserved: \(light ? "light" : "dark")")
    }
}
