import XCTest

/// End-to-end tests for explorer profiles, the quiz, and daily streaks.
final class ExplorerUITests: GlobeTimeUITestCase {
    func testFirstLaunchCreatesAnExplorer() {
        app.launch()
        XCTAssertTrue(app.staticTexts["editor.title"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["editor.title"].label, "Welcome to Globe Time!")
        let save = app.buttons["editor.save"]
        XCTAssertFalse(save.isEnabled, "needs a name and an avatar")

        app.buttons["editor.avatar.boy"].tap()
        XCTAssertFalse(save.isEnabled, "still needs a name")
        let name = app.textFields["editor.name"]
        name.tap()
        name.typeText("Leo")
        XCTAssertTrue(save.isEnabled)
        save.tap()

        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Spin the globe, Leo!")
        XCTAssertTrue(element("explorer.chip").label.hasPrefix("Leo"))
    }

    func testPickerChoosesBetweenExplorersAndCanSwitch() {
        app.launchArguments += ["-explorer", "Ava:girl", "-explorer", "Leo:boy"]
        app.launch()
        XCTAssertTrue(app.staticTexts["picker.title"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["picker.explorer.Ava"].exists)
        XCTAssertTrue(app.buttons["picker.add"].exists)
        app.buttons["picker.explorer.Leo"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Spin the globe, Leo!")

        element("explorer.chip").tap()
        XCTAssertTrue(app.buttons["log.switch"].waitForExistence(timeout: 5))
        app.buttons["log.switch"].tap()
        XCTAssertTrue(app.staticTexts["picker.title"].waitForExistence(timeout: 5))
        app.buttons["picker.explorer.Ava"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Spin the globe, Ava!")
    }

    func testQuizShowsKeepExploringScreenUntilAFactHasThreeStars() {
        launchAsExplorer()
        app.buttons["quiz.button"].tap()
        XCTAssertTrue(element("quiz.locked").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["quiz.locked.title"].label, "Keep exploring, Ava!")
        XCTAssertTrue(element("quiz.locked.avatar").exists, "the explorer appears in an exploring pose")
        app.buttons["quiz.locked.back"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 5))
    }

    func testQuizRoundFromMasteredFacts() {
        launchAsExplorer(extraArguments: ["-masteredPlace", "country-fra"])
        app.buttons["quiz.button"].tap()
        XCTAssertTrue(element("quiz.question").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["quiz.prompt"].label, "Which country is this fact about?")
        XCTAssertEqual(app.staticTexts["quiz.counter"].label, "1 of 5")
        XCTAssertFalse(app.staticTexts["quiz.fact"].label.contains("France"), "the answer is hidden")

        // Miss the first question on purpose, then get the rest right.
        let wrong = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'quiz.choice.' AND identifier != 'quiz.choice.country-fra'"))
        wrong.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["quiz.feedback"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["quiz.feedback"].label, "Good try! It's France.")
        XCTAssertTrue(app.staticTexts["quiz.fact"].label.contains("France"), "the full fact is revealed")
        app.buttons["quiz.next"].tap()

        for number in 2...5 {
            XCTAssertEqual(app.staticTexts["quiz.counter"].label, "\(number) of 5")
            app.buttons["quiz.choice.country-fra"].tap()
            XCTAssertEqual(app.staticTexts["quiz.feedback"].label, "Yes! It's France!")
            app.buttons["quiz.next"].tap()
        }
        XCTAssertTrue(element("quiz.finished").waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["quiz.score"].label, "4 out of 5")
        XCTAssertEqual(element("quiz.stars").label, "2 of 3 stars")
        app.buttons["quiz.done"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 5))
    }

    func testReadingLevelStepsEasierAndHarderOnTheFactCard() {
        // Kansas facts ship with all four reading levels.
        launchAsExplorer("Leo:boy:early", center: (latitude: 38.5, longitude: -98.0))
        landAndChoose("state")
        let level = element("fact.readingLevel")
        let text = app.staticTexts["fact.text"]
        XCTAssertEqual(level.label, "Reading level 2 of 4, Early Reader")
        let earlyText = text.label

        app.buttons["fact.easier"].tap()
        XCTAssertEqual(level.label, "Reading level 1 of 4, Starter")
        XCTAssertNotEqual(text.label, earlyText, "the same fact in easier words")
        XCTAssertFalse(app.buttons["fact.easier"].isEnabled, "Starter is the easiest")

        for _ in 0..<3 { app.buttons["fact.harder"].tap() }
        XCTAssertEqual(level.label, "Reading level 4 of 4, Storyteller")
        XCTAssertFalse(app.buttons["fact.harder"].isEnabled, "Storyteller is the hardest")
        XCTAssertNotEqual(text.label, earlyText, "back to the original read-aloud text")
    }

    func testNewExplorerPicksAReadingLevel() {
        app.launch()
        XCTAssertTrue(app.staticTexts["editor.title"].waitForExistence(timeout: 20))
        app.buttons["editor.avatar.girl"].tap()
        let name = app.textFields["editor.name"]
        name.tap()
        name.typeText("Ava")
        let starter = app.buttons["editor.level.starter"]
        for _ in 0..<4 where !starter.isHittable { app.swipeUp() }
        starter.tap()
        XCTAssertTrue(starter.isSelected)
        XCTAssertFalse(app.buttons["editor.level.storyteller"].isSelected)
        for _ in 0..<4 where !app.buttons["editor.save"].isHittable { app.swipeUp() }
        app.buttons["editor.save"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
    }

    func testDailyStreakGrowsAndShowsInTheExplorerLog() {
        launchAsExplorer(extraArguments: ["-pastStreakDays", "2"])
        XCTAssertTrue(element("explorer.chip").label.contains("2 day streak"))

        landAndChoose("country")
        XCTAssertTrue(element("streak.banner").waitForExistence(timeout: 3))
        XCTAssertTrue(element("streak.banner").label.contains("3 days in a row"))
        XCTAssertTrue(element("explorer.chip").label.contains("3 day streak"))

        element("explorer.chip").tap()
        XCTAssertTrue(app.staticTexts["log.streak"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["log.streak"].label, "3 days in a row")
        XCTAssertTrue(element("log.days").label.contains("3"))
        XCTAssertTrue(element("log.heard").label.contains("1"))
        app.buttons["log.done"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
    }
}
