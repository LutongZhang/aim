import XCTest
final class ReplayTests:XCTestCase {
    private func start(changed:Bool = false,pair:Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-aimReplay","-aiComposition","NO"] + (pair ? ["-pair"] : []) + (changed ? ["-changedScene"] : [])
        app.launch()
        let button = app.buttons["recommend"]
        XCTAssertTrue(button.waitForExistence(timeout:10))
        button.tap()
        return app
    }
    private func record(_ name:String) {
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    func testAICompositionSwitch() {
        let app = XCUIApplication()
        app.launchArguments = ["-aimReplay","-aiComposition","NO"]
        app.launch()
        let toggle = app.switches["aiComposition"]
        XCTAssertTrue(toggle.waitForExistence(timeout:10))
        toggle.tap()
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.buttons["本地构图"].waitForExistence(timeout:3))
        record("CompositionChoice")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.2)).tap()
        XCTAssertTrue(app.buttons["本地构图"].waitForNonExistence(timeout:3))
        app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.45)).tap()
        XCTAssertTrue(app.staticTexts["hint"].label.contains("白框"))
        XCTAssertFalse(app.buttons["option0"].exists)
        record("SubjectBeforeComposition")
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.staticTexts["为白框主体构图"].waitForExistence(timeout:3))
        app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "AI 构图")).firstMatch.tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertEqual(toggle.value as? String,"1")
        toggle.tap()
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["本地构图"].exists)
    }
    func testManualCapture() {
        let app = start()
        app.buttons["option0"].tap()
        let status = app.staticTexts["hint"]
        XCTAssertTrue(status.label.contains("重合"))
        XCTAssertTrue(app.staticTexts["suggestion"].label.contains("建议"))
        XCTAssertTrue(app.images["referenceThumbnail"].exists)
        record("Aligning")
        for _ in 0..<12 {
            if status.label.contains("已就绪") {break}
            app.buttons["step"].tap()
        }
        XCTAssertTrue(status.label.contains("已就绪"))
        XCTAssertFalse(app.staticTexts["suggestion"].exists)
        record("Ready")
        app.buttons["shutter"].tap()
        XCTAssertTrue(status.label.contains("模拟照片已保存"))
        app.buttons["exit"].tap()
        XCTAssertFalse(app.buttons["option0"].exists)
        XCTAssertFalse(app.images["referenceThumbnail"].exists)
    }
    func testMultiAnchor() {
        let app = start(pair:true)
        app.buttons["option0"].tap()
        let status = app.staticTexts["hint"]
        XCTAssertTrue(status.label.contains("1/2"),status.label)
        record("PairAdjust")
        app.buttons["step"].tap()
        XCTAssertTrue(status.label.contains("已就绪"),status.label)
        record("PairReady")
    }
    func testChangedBackground() {
        let app = start(changed:true)
        app.buttons["option2"].tap()
        XCTAssertTrue(app.staticTexts["hint"].label.contains("画面已变化"))
        record("Rejected")
    }
}
