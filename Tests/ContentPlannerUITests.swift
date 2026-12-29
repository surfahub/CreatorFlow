import XCTest

final class ContentPlannerUITests: XCTestCase {
    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["add-content"].waitForExistence(timeout: 8))
        return app
    }

    @MainActor
    private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.exists && element.isHittable)
    }

    @MainActor
    func testPlannerReadyAndPublishFlow() {
        let app = launch()
        capture(app, name: "planner")
        let row = app.buttons["open-content-Three 45s, one sunny groove"]
        reveal(row, in: app)
        row.tap()
        XCTAssertTrue(app.buttons["share-brief"].waitForExistence(timeout: 5))
        capture(app, name: "detail")
        let publish = app.buttons["status-published"]
        reveal(publish, in: app)
        publish.tap()
        XCTAssertFalse(app.buttons["edit-content"].exists)
        app.swipeDown()
        capture(app, name: "published")
        let delete = app.buttons["delete-content"]
        reveal(delete, in: app)
        delete.tap()
        let confirm = app.sheets["Delete this content permanently?"].buttons["Delete content"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.buttons["add-content"].waitForExistence(timeout: 5))
        XCTAssertFalse(row.exists)
    }

    @MainActor
    func testCreateIndependentIdea() {
        let app = launch()
        app.buttons["add-content"].tap()
        let title = app.textFields["content-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("A new photo series")
        app.buttons["format-story"].tap()
        app.buttons["save-content"].tap()
        XCTAssertTrue(app.buttons["status-draft"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A new photo series"].exists)
        let back = app.buttons["back-to-calendar"]
        back.tap()
        XCTAssertTrue(app.buttons["open-content-A new photo series"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testEditorOpensAndCancels() {
        let app = launch()
        app.buttons["add-content"].tap()
        XCTAssertTrue(app.textFields["content-title"].waitForExistence(timeout: 5))
        capture(app, name: "editor")
        app.buttons["cancel-editor"].tap()
        XCTAssertTrue(app.buttons["add-content"].waitForExistence(timeout: 5))
    }
}
