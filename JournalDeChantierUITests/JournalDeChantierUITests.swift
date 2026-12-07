import XCTest

final class JournalDeChantierUITests: XCTestCase {
    func testJournalHomeScreen() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["Journal de chantier"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["addEntryButton"].exists)

        if ProcessInfo.processInfo.environment["CAPTURE_SCREENSHOTS"] == "1" {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "journal-home"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
