import XCTest

/// End-to-end tests driving the real app in the simulator with silent speech.
final class GlobeTimeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
    }

    private func launch(center: (latitude: Double, longitude: Double)? = nil) {
        if let center {
            app.launchArguments += ["-initialLatitude", "\(center.latitude)", "-initialLongitude", "\(center.longitude)"]
        }
        app.launch()
        XCTAssertTrue(app.staticTexts["header.title"].waitForExistence(timeout: 20), "the game screen should appear")
    }

    private var globe: XCUIElement { app.descendants(matching: .any)["globe.view"].firstMatch }
    private func panel(_ name: String) -> XCUIElement { app.descendants(matching: .any)["panel.\(name)"].firstMatch }

    func testLaunchShowsGlobeAndSpinHint() {
        launch()
        XCTAssertTrue(globe.waitForExistence(timeout: 5))
        XCTAssertTrue(panel("ready").exists)
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Give the globe a spin!")
        XCTAssertTrue(app.buttons["spin.button"].exists)
    }

    func testTapGlobeLandsPicksLevelAndCyclesFacts() {
        launch()
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["landing.title"].label.contains("United States"))
        for level in ["continent", "country", "state", "city"] {
            XCTAssertTrue(app.buttons["level.chip.\(level)"].exists, "missing \(level) chip")
        }

        app.buttons["level.chip.state"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
        let factText = app.staticTexts["fact.text"]
        XCTAssertTrue(factText.exists)
        let firstFact = factText.label
        XCTAssertGreaterThan(firstFact.count, 20)
        XCTAssertEqual(app.staticTexts["fact.place"].label, "Oklahoma")
        XCTAssertEqual(app.staticTexts["fact.progress"].label, "Fact 1 of 25 heard")

        app.buttons["fact.another"].tap()
        XCTAssertTrue(app.staticTexts["fact.progress"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["fact.progress"].label, "Fact 2 of 25 heard")
        XCTAssertNotEqual(app.staticTexts["fact.text"].label, firstFact)

        app.buttons["fact.repeat"].tap()
        app.buttons["fact.back"].tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 3))
        app.buttons["level.chip.city"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["fact.place"].label, "Oklahoma City")

        app.buttons["fact.spinAgain"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testSpinButtonThenTouchStopsTheGlobe() {
        launch()
        app.buttons["spin.button"].tap()
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Wheee!")
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["landing.title"].label.isEmpty)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'level.chip.'")).count >= 1)
    }

    func testFlickSpinsTheGlobe() {
        launch()
        globe.swipeLeft(velocity: .fast)
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3), "a fast swipe should set the globe spinning")
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
    }

    func testWaterLandingThenNextLandingHopsToLand() {
        launch(center: (latitude: 0, longitude: -150))
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["landing.title"].label, "The Pacific Ocean")
        XCTAssertTrue(app.buttons["level.chip.ocean"].exists)
        app.buttons["level.chip.ocean"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["fact.place"].label, "Pacific Ocean")

        app.buttons["fact.spinAgain"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["landing.title"].label.contains("Ocean"), "two water landings in a row are not allowed")
        XCTAssertTrue(app.staticTexts["landing.subtitle"].label.contains("hopped"))
        XCTAssertTrue(app.buttons["level.chip.country"].exists)
    }

    func testSettingsSheetOpensAndCloses() {
        launch()
        app.buttons["settings.button"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        // A Form toggle is a `switch` on iPhone but may be nested differently on iPad; match by identifier only.
        XCTAssertTrue(app.descendants(matching: .any)["settings.autoRead"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["settings.tryVoice"].tap()
        app.buttons["settings.done"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testLandscapeLayoutStillWorks() {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        launch()
        XCTAssertTrue(globe.waitForExistence(timeout: 5))
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        app.buttons["level.chip.country"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
    }
}
