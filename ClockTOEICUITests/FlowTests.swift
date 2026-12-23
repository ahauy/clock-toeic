import XCTest

final class FlowTests: XCTestCase {
    @MainActor private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testHandwrittenTime() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["addAlarm"].tap()
        XCTAssertTrue(app.buttons["writeTime"].waitForExistence(timeout: 8))
        app.buttons["writeTime"].tap()
        let apply = app.buttons["Dùng giờ này"]
        XCTAssertFalse(apply.isEnabled)
        for i in 0..<4 {
            let pad = app.descendants(matching: .any)["digit\(i)"]
            let top = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            let bottom = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            top.press(forDuration: 0.1, thenDragTo: bottom)
        }
        XCTAssertEqual(app.staticTexts["recognizedTime"].label, "11:11")
        capture("Handwriting")
        apply.tap()
        XCTAssertTrue(app.buttons["saveAlarm"].waitForExistence(timeout: 4))
        app.buttons["Hủy"].tap()
    }

    @MainActor func testPreviewAndCancel() {
        let app = XCUIApplication()
        app.launch()
        let preview = app.buttons["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 8))
        preview.tap()
        let first = app.buttons["choice0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        capture("Question")
        first.tap()
        app.buttons["continueQuiz"].tap()
        app.buttons["exitQuiz"].tap()
        app.buttons["Hủy phiên"].tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 4))
    }

    @MainActor func testEditorAndLibrary() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["addAlarm"].waitForExistence(timeout: 8))
        capture("Home")
        app.buttons["addAlarm"].tap()
        XCTAssertTrue(app.buttons["10 câu"].waitForExistence(timeout: 8))
        app.buttons["10 câu"].tap()
        capture("Editor")
        XCTAssertEqual(app.textFields["duration"].value as? String, "300")
        app.buttons["Hủy"].tap()
        app.tabBars.buttons["Kho câu hỏi"].tap()
        XCTAssertTrue(app.navigationBars["Kho câu hỏi"].waitForExistence(timeout: 5))
        capture("Library")
    }
}
