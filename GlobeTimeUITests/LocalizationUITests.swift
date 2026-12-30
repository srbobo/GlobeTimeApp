import XCTest

/// The app follows the language iOS picked for it; these launch it in Spanish and in Arabic (right to left).
final class LocalizationUITests: GlobeTimeUITestCase {
    private func launch(language: String, locale: String) {
        app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                                "-explorer", "Ava:girl", "-explorer", "Leo:boy"]
        app.launch()
    }

    func testSpanishExplorerPickerSpeaksSpanish() {
        launch(language: "es", locale: "es_MX")
        let title = app.staticTexts["picker.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 20), "the explorer picker should appear")
        XCTAssertEqual(title.label, "¿Quién explora esta noche?")
        XCTAssertTrue(app.buttons["picker.explorer.Ava"].label.hasPrefix("Jugar como"), "button labels are Spanish too")

        app.buttons["picker.explorer.Leo"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "¡Gira el globo, Leo!")
    }

    func testArabicReachesThePickerAndSettingsShowsTheLanguageSection() {
        launch(language: "ar", locale: "ar_SA")
        XCTAssertTrue(app.staticTexts["picker.title"].waitForExistence(timeout: 20), "the explorer picker should appear")
        XCTAssertEqual(app.staticTexts["picker.title"].label, "من سيستكشف الليلة؟")
        app.buttons["picker.explorer.Ava"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))

        app.buttons["settings.button"].tap()
        let question = element("parentalGate.question")
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Settings is behind the grown-ups gate")
        answerSpelledOutQuestion(question.label, locale: Locale(identifier: "ar"))

        XCTAssertTrue(element("settings.language").waitForExistence(timeout: 10), "Settings has a language section")
        XCTAssertTrue(element("settings.language").label.contains("العربية"), "it names the current language")
        XCTAssertTrue(element("settings.language.change").exists)
        XCTAssertTrue(element("settings.voice.englishOnly").waitForExistence(timeout: 5),
                      "the voice section explains that the natural voice speaks English only")
    }

    /// Finds the two numbers in a question like "كم يساوي سبعة في ثمانية؟" and taps their product on the keypad.
    private func answerSpelledOutQuestion(_ question: String, locale: Locale) {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = locale
        var found: [(position: Int, number: Int)] = []
        for number in 6...9 {
            guard let word = formatter.string(from: NSNumber(value: number)) else { continue }
            var searchRange = question.startIndex..<question.endIndex
            while let range = question.range(of: word, range: searchRange) {
                found.append((question.distance(from: question.startIndex, to: range.lowerBound), number))
                searchRange = range.upperBound..<question.endIndex
            }
        }
        let factors = found.sorted { $0.position < $1.position }.map(\.number)
        XCTAssertEqual(factors.count, 2, "the question names two numbers: \(question)")
        let answer = (factors.first ?? 0) * (factors.last ?? 0)
        for digit in String(answer) {
            app.buttons["parentalGate.key.\(digit)"].tap()
        }
    }
}
