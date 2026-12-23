import XCTest

/// Drives the real app in the simulator: first launch, add a stream, play it.
final class SmokeTests: XCTestCase {
    private let stream = "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAddStreamAndPlay() {
        let app = XCUIApplication()
        app.launch()

        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 10) { allow.tap() }

        let accept = app.buttons["I understand"]
        XCTAssertTrue(accept.waitForExistence(timeout: 20), "Safety notice should show on first launch")
        snapshot("1-safety-notice")
        accept.tap()

        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 10))
        snapshot("2-home-empty")

        app.tabBars.buttons["Sources"].tap()
        app.buttons["Add source"].firstMatch.tap()
        app.buttons["M3U / M3U8 playlist link"].firstMatch.tap()
        let name = app.textFields["Name (optional)"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Test stream")
        let address = app.textFields["https://example.com/playlist.m3u"]
        address.tap()
        address.typeText(stream)
        snapshot("3-add-source")
        app.buttons["Save"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 30), "The editor closes once the source loads")

        app.tabBars.buttons["Cast"].tap()
        snapshot("4-cast")
        app.tabBars.buttons["Home"].tap()
        let group = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Channels'")).firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        snapshot("5-home-with-source")
        group.tap()
        let channel = app.buttons.matching(NSPredicate(format: "label CONTAINS 'devstreaming-cdn.apple.com'")).firstMatch
        XCTAssertTrue(channel.waitForExistence(timeout: 10))
        channel.tap()

        // The mini player's button reads "Pause" only while the stream is playing.
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 60), "Stream should start playing")
        snapshot("6-mini-player")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'devstreaming-cdn.apple.com'")).allElementsBoundByIndex.last?.tap()
        XCTAssertTrue(app.navigationBars["Now Playing"].waitForExistence(timeout: 10))

        // Time advances, so frames are really being played.
        let elapsed = app.staticTexts["elapsed"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 20))
        let first = elapsed.label
        let advanced = expectation(for: NSPredicate(format: "label != %@", first), evaluatedWith: elapsed)
        wait(for: [advanced], timeout: 20)
        snapshot("7-player")
    }

    @MainActor
    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
