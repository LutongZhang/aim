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
        let setup = app.alerts["AI 设置"]
        XCTAssertTrue(setup.waitForExistence(timeout:3))
        XCTAssertTrue(setup.textFields["openAIModel"].exists)
        setup.buttons["保存并启用"].tap()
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
        XCTAssertTrue(app.staticTexts["选择构图方式"].waitForExistence(timeout:3))
        app.buttons["AI 构图"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertEqual(toggle.value as? String,"1")
        toggle.tap()
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["本地构图"].exists)
    }
    func testReasoningEffortSettings() {
        let app=XCUIApplication()
        app.launchArguments=["-aimReplay","-aiComposition","NO","-openAIModel","gpt-6.3-astra"]
        app.launch()
        let open=app.descendants(matching:.any).matching(identifier:"aiSettings").firstMatch
        XCTAssertTrue(open.waitForExistence(timeout:10));open.tap()
        let setup=app.alerts["AI 设置"],effort=setup.textFields["openAIReasoningEffort"]
        XCTAssertTrue(effort.waitForExistence(timeout:3))
        let original=effort.value as? String ?? "模型默认"
        func choose(_ value:String) {
            effort.tap()
            let wheel=app.pickerWheels.firstMatch
            XCTAssertTrue(wheel.waitForExistence(timeout:3));wheel.adjust(toPickerWheelValue:value)
            XCTAssertEqual(effort.value as? String,value)
        }
        choose("高")
        setup.buttons["保存并启用"].tap()
        app.terminate();app.launch();open.tap()
        XCTAssertEqual(effort.value as? String,"高")
        choose("低")
        setup.buttons["取消"].tap();open.tap()
        XCTAssertEqual(effort.value as? String,"高")
        let menu=setup.buttons["openAIModelMenu"]
        menu.tap();app.buttons["gpt-4o"].tap()
        XCTAssertFalse(effort.isEnabled)
        menu.tap();app.buttons["gpt-6.3-astra"].tap()
        XCTAssertTrue(effort.isEnabled);XCTAssertEqual(effort.value as? String,"高")
        choose(original);setup.buttons["保存并启用"].tap()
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
    func testLocalCardsScrollWithoutMovingActions() {
        let app=start()
        let cards=app.scrollViews["compositionCards"], first=app.buttons["option0"]
        let fourth=app.buttons["option3"], fifth=app.buttons["option4"]
        let exit=app.buttons["exit"], again=app.buttons["recommend"]
        XCTAssertTrue(first.waitForExistence(timeout:5))
        XCTAssertTrue(first.isHittable && app.buttons["option2"].isHittable)
        XCTAssertFalse(fourth.isHittable || fifth.isHittable)
        let exitX=exit.frame.midX, againX=again.frame.midX
        cards.swipeLeft()
        XCTAssertTrue(fourth.isHittable && fifth.isHittable)
        XCTAssertTrue(exit.isHittable && again.isHittable)
        XCTAssertEqual(exit.frame.midX,exitX,accuracy:1)
        XCTAssertEqual(again.frame.midX,againX,accuracy:1)
        fourth.tap()
        XCTAssertTrue(fourth.isSelected)
        fifth.tap()
        XCTAssertTrue(fifth.isSelected && !fourth.isSelected)
        XCTAssertTrue(app.images["referenceThumbnail"].exists)
        again.tap()
        XCTAssertTrue(first.isHittable && !fifth.isHittable)
        exit.tap()
        XCTAssertFalse(first.exists || fifth.exists)
    }
    func testDiscoveryAndManualIntent() {
        let app=XCUIApplication()
        app.launchArguments=["-aimReplay","-aiComposition","YES"]
        app.launch()
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.staticTexts["选择构图方式"].waitForExistence(timeout:5))
        app.buttons["AI 构图"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["option2"].exists)
        app.buttons["exit"].tap()
        app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.45)).tap()
        app.buttons["recommend"].tap()
        app.buttons["AI 主体 + AI 构图"].tap()
        let pair=app.buttons["option2"]
        XCTAssertTrue(pair.waitForExistence(timeout:5))
        XCTAssertTrue(pair.label.contains("拍人物和右侧地标"),pair.label)
        pair.tap()
        XCTAssertTrue(app.staticTexts["compositionReason"].label.contains("呼应"))
        app.buttons["exit"].tap()
        app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.45)).tap()
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.staticTexts["选择构图方式"].waitForExistence(timeout:3))
        app.buttons["AI 构图"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
        XCTAssertFalse(pair.exists)
        XCTAssertTrue(app.buttons["option0"].label.contains("拍人物"))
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
    func testCancelKeySetupKeepsLocalAvailable() {
        let app=XCUIApplication()
        app.launchArguments=["-aimReplay","-aiComposition","NO","-missingAIKey"]
        app.launch()
        let toggle=app.switches["aiComposition"]
        toggle.tap()
        let setup=app.alerts["AI 设置"]
        XCTAssertTrue(setup.waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["option0"].exists)
        setup.buttons["取消"].tap()
        XCTAssertEqual(toggle.value as? String,"0")
        app.buttons["recommend"].tap()
        XCTAssertTrue(app.buttons["option0"].waitForExistence(timeout:3))
    }
    func testChangedBackground() {
        let app = start(changed:true)
        app.buttons["option2"].tap()
        XCTAssertTrue(app.staticTexts["hint"].label.contains("画面已变化"))
        record("Rejected")
    }
}
