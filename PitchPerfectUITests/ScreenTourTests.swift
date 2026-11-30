import XCTest

/// Walks through every screen and saves a screenshot of each, for visual review.
/// Set TEST_RUNNER_SCREENSHOT_DIR to choose where the PNGs go.
final class ScreenTourTests: XCTestCase {
    private var dir: String { ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? NSTemporaryDirectory() }

    private func snap(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation
            .write(to: URL(fileURLWithPath: dir).appendingPathComponent("pitchperfect-\(name).png"))
    }

    @MainActor
    func testTour() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["livePitch"].waitForExistence(timeout: 10))
        sleep(1)
        snap("1-home")

        app.buttons["livePitch"].tap()
        sleep(3)
        snap("2-live-pitch")
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["infinite"].tap()
        sleep(2)
        snap("3-infinite-ready")
        app.buttons["Start"].tap()
        sleep(3)
        snap("4-infinite-playing")
        sleep(10)
        snap("5-infinite-later")
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["rangeFinder"].tap()
        sleep(2)
        snap("6-range-finder")
    }
}
