import XCTest

final class FlowTests: XCTestCase {
    @MainActor func testPreviewAndCancel() {
        let app = XCUIApplication()
        app.launch()
        let preview = app.buttons["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 8))
        preview.tap()
        let first = app.buttons["choice0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        app.buttons["continueQuiz"].tap()
        app.buttons["exitQuiz"].tap()
        app.buttons["Hủy phiên"].tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 4))
    }

    @MainActor func testEditorAndLibrary() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["addAlarm"].tap()
        app.buttons["10 câu"].tap()
        XCTAssertEqual(app.textFields["duration"].value as? String, "300")
        app.buttons["Hủy"].tap()
        app.tabBars.buttons["Kho câu hỏi"].tap()
        XCTAssertTrue(app.navigationBars["Kho câu hỏi"].waitForExistence(timeout: 5))
    }
}
