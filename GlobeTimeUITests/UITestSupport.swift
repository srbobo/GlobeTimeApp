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

    /// Swipes a list up until `target` is on screen (Forms only create rows near the screen,
    /// and a sheet shows fewer rows in landscape or on smaller iPads).
    @discardableResult
    func scrollTo(_ target: XCUIElement, maxSwipes: Int = 6) -> XCUIElement {
        for _ in 0..<maxSwipes where !(target.exists && target.isHittable) {
            app.swipeUp()
        }
        return target
    }

    /// Taps the gear and answers the grown-ups-only question, the way a parent would.
    func openSettings() {
        app.buttons["settings.button"].tap()
        let question = element("parentalGate.question")
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Settings is behind the grown-ups gate")
        answerParentalGate(question.label)
    }

    /// Reads "What is seven times eight?" and taps the answer's digits on the gate's keypad.
    func answerParentalGate(_ question: String, offBy offset: Int = 0) {
        let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        let factors = question.lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .compactMap { words.firstIndex(of: String($0)) }
        XCTAssertEqual(factors.count, 2, "the question names two numbers: \(question)")
        let answer = (factors.first ?? 0) * (factors.last ?? 0) + offset
        for digit in String(answer) {
            app.buttons["parentalGate.key.\(digit)"].tap()
        }
    }

    /// Lands on the globe's center (central United States by default) and picks a level.
    func landAndChoose(_ level: String) {
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        app.buttons["level.chip.\(level)"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
    }
}
