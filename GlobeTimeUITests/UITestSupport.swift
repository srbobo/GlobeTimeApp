import XCTest

/// Shared launch helpers for Globe Time's end-to-end tests (silent speech, in-memory storage).
class GlobeTimeUITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
    }

    /// Launches with an explorer already created and waits for the globe screen.
    func launchAsExplorer(_ explorer: String = "Ava:girl", center: (latitude: Double, longitude: Double)? = nil,
                          extraArguments: [String] = []) {
        app.launchArguments += ["-explorer", explorer] + extraArguments
        if let center {
            app.launchArguments += ["-initialLatitude", "\(center.latitude)", "-initialLongitude", "\(center.longitude)"]
        }
        app.launch()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20), "the game screen should appear")
    }

    var globe: XCUIElement { element("globe.view") }

    func panel(_ name: String) -> XCUIElement { element("panel.\(name)") }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Lands on the globe's center (central United States by default) and picks a level.
    func landAndChoose(_ level: String) {
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        app.buttons["level.chip.\(level)"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
    }
}
