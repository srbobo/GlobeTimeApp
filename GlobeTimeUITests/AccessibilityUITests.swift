import XCTest

/// End-to-end checks for the App Store accessibility labels Globe Time claims: Larger Text and Reduced Motion.
final class AccessibilityUITests: GlobeTimeUITestCase {
    /// The largest accessibility text size in Settings › Accessibility › Display & Text Size › Larger Text.
    private let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    func testLargestTextKeepsTheWholeSpinReachable() {
        launchAsExplorer(extraArguments: largestText)
        snapshot("1-ready")
        XCTAssertTrue(app.buttons["spin.button"].isHittable)
        XCTAssertTrue(app.buttons["quiz.button"].isHittable)
        XCTAssertTrue(app.buttons["settings.button"].isHittable)
        XCTAssertTrue(element("explorer.chip").isHittable)

        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        snapshot("2-landed")
        let chip = scrollTo(app.buttons["level.chip.state"])
        XCTAssertTrue(chip.isHittable, "the level chips can be reached at the largest text size")
        chip.tap()

        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
        snapshot("3-fact")
        XCTAssertGreaterThan(app.staticTexts["fact.text"].label.count, 20)
        let spinAgain = scrollTo(app.buttons["fact.spinAgain"])
        XCTAssertTrue(spinAgain.isHittable, "Spin again can be reached at the largest text size")
        spinAgain.tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testLargestTextKeepsTheGrownUpsGateUsable() {
        launchAsExplorer(extraArguments: largestText)
        app.buttons["settings.button"].tap()
        let question = element("parentalGate.question")
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        snapshot("4-gate")
        for digit in 0...9 {
            XCTAssertTrue(scrollTo(app.buttons["parentalGate.key.\(digit)"]).isHittable, "key \(digit) is reachable")
        }
    }

    func testLargestTextOnTheExplorerPicker() {
        app.launchArguments += ["-explorer", "Ava:girl", "-explorer", "Leo:boy"] + largestText
        app.launch()
        XCTAssertTrue(app.staticTexts["picker.title"].waitForExistence(timeout: 20))
        snapshot("5-picker")
        let leo = scrollTo(app.buttons["picker.explorer.Leo"])
        XCTAssertTrue(leo.isHittable, "every explorer can be picked at the largest text size")
        leo.tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
    }

    func testLargestTextKeepsTheQuizPlayable() {
        launchAsExplorer(extraArguments: ["-masteredPlace", "country-fra"] + largestText)
        app.buttons["quiz.button"].tap()
        XCTAssertTrue(element("quiz.question").waitForExistence(timeout: 5))
        snapshot("6-quiz")
        let answer = scrollTo(app.buttons["quiz.choice.country-fra"])
        XCTAssertTrue(answer.isHittable, "the answers can be reached at the largest text size")
        answer.tap()
        XCTAssertTrue(app.staticTexts["quiz.feedback"].waitForExistence(timeout: 3))
        snapshot("7-quiz-answered")
        XCTAssertTrue(scrollTo(app.buttons["quiz.next"]).isHittable)
    }

    func testLargestTextInTheExplorerLog() {
        launchAsExplorer(extraArguments: ["-pastStreakDays", "2"] + largestText)
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        scrollTo(app.buttons["level.chip.country"]).tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
        snapshot("8-fact-with-streak")
        element("explorer.chip").tap()
        XCTAssertTrue(app.staticTexts["log.streak"].waitForExistence(timeout: 5))
        snapshot("9-log")
        XCTAssertTrue(app.buttons["log.done"].isHittable)
    }

    func testAccessibleModeSpinsWithAButtonAndStopsByItself() {
        launchAsExplorer(extraArguments: ["-accessibleMode"])
        XCTAssertFalse(app.buttons["spin.button"].exists)
        let spin = app.buttons["spin.auto"]
        XCTAssertTrue(spin.isHittable)

        globe.tap()
        globe.swipeLeft(velocity: .fast)
        XCTAssertFalse(panel("landed").waitForExistence(timeout: 2), "the globe ignores touches")
        XCTAssertFalse(panel("spinning").exists)

        spin.tap()
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3))
        snapshot("10-accessible-spinning")
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 10), "the globe lands by itself")
        XCTAssertFalse(app.staticTexts["landing.title"].label.isEmpty)
        snapshot("11-accessible-landed")

        app.buttons["landing.spinAgain"].tap()
        XCTAssertTrue(app.buttons["spin.auto"].waitForExistence(timeout: 3))
    }

    func testAccessibleModeIsAGrownUpSetting() {
        launchAsExplorer()
        openSettings()
        let toggle = scrollTo(app.switches["settings.accessibleMode"])
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["settings.done"].tap()
        XCTAssertTrue(app.buttons["spin.auto"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["spin.button"].exists)
    }

    func testReducedMotionStillSpinsAndLands() {
        launchAsExplorer(extraArguments: ["-reduceMotion"])
        app.buttons["spin.button"].tap()
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3))
        // Calm spins are short: the globe comes to rest on its own within a few seconds.
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 12), "a reduced-motion spin settles quickly")

        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["landing.title"].label.isEmpty)
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
