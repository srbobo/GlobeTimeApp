import XCTest

/// End-to-end tests for the core globe game: spin, stop, land, pick a level, hear one fact.
final class GlobeTimeUITests: GlobeTimeUITestCase {
    func testLaunchShowsGlobeAndPersonalSpinHint() {
        launchAsExplorer()
        XCTAssertTrue(globe.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Spin the globe, Ava!")
        XCTAssertTrue(app.buttons["spin.button"].exists)
        XCTAssertTrue(app.buttons["quiz.button"].exists)
        XCTAssertTrue(element("explorer.chip").label.hasPrefix("Ava"))
    }

    func testOneFactPerSpinWithStars() {
        launchAsExplorer()
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["landing.title"].label.contains("United States"))
        for level in ["continent", "country", "state", "city"] {
            XCTAssertTrue(app.buttons["level.chip.\(level)"].exists, "missing \(level) chip")
        }

        app.buttons["level.chip.state"].tap()
        XCTAssertTrue(panel("fact").waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.staticTexts["fact.text"].label.count, 20)
        XCTAssertEqual(app.staticTexts["fact.place"].label, "Oklahoma")
        XCTAssertEqual(element("fact.stars").label, "1 of 3 stars")
        XCTAssertEqual(app.staticTexts["fact.mastery"].label, "Seen 1 time. 2 more for the quiz!")

        // One fact per spin: there is no way to pick another level or another fact.
        XCTAssertFalse(app.buttons["level.chip.city"].exists)
        XCTAssertFalse(app.buttons["fact.another"].exists)
        XCTAssertFalse(app.buttons["fact.back"].exists)

        app.buttons["fact.repeat"].tap()
        XCTAssertEqual(element("fact.stars").label, "1 of 3 stars", "hearing it again is not a new showing")

        app.buttons["fact.spinAgain"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testLandingShowsCountryOverviewAboveTheLevelChips() {
        launchAsExplorer()
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        let overview = element("landing.overview")
        XCTAssertTrue(overview.waitForExistence(timeout: 3))
        XCTAssertEqual(element("overview.flag").label, "Flag of the United States")
        XCTAssertTrue(element("overview.capital").label.contains("Washington, D.C."))
        XCTAssertTrue(element("overview.hello").label.contains("Hello in English"))

        let chip = app.buttons["level.chip.continent"]
        XCTAssertTrue(chip.exists)
        XCTAssertLessThanOrEqual(overview.frame.maxY, chip.frame.minY, "the overview sits above the level chips")
    }

    func testSpinButtonThenTouchStopsTheGlobe() {
        launchAsExplorer()
        app.buttons["spin.button"].tap()
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["hint.title"].label, "Wheee!")
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["landing.title"].label.isEmpty)
        XCTAssertGreaterThanOrEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'level.chip.'")).count, 1)
    }

    func testFlickSpinsTheGlobe() {
        launchAsExplorer()
        globe.swipeLeft(velocity: .fast)
        XCTAssertTrue(panel("spinning").waitForExistence(timeout: 3), "a fast swipe should set the globe spinning")
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
    }

    func testWaterLandingThenNextLandingHopsToLand() {
        launchAsExplorer(center: (latitude: 0, longitude: -150))
        globe.tap()
        XCTAssertTrue(panel("landed").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["landing.title"].label, "The Pacific Ocean")
        XCTAssertFalse(element("landing.overview").exists, "oceans have no country overview")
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
        XCTAssertTrue(element("landing.overview").exists, "the hop to land shows that country's overview")
    }

    func testGrownUpsGateKeepsSettingsLockedUntilAnswered() {
        launchAsExplorer()
        app.buttons["settings.button"].tap()
        let question = element("parentalGate.question")
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Settings"].exists, "Settings stays hidden behind the gate")

        let firstQuestion = question.label
        answerParentalGate(firstQuestion, offBy: 1)
        XCTAssertTrue(element("parentalGate.hint").label.contains("Not quite"))
        XCTAssertNotEqual(question.label, firstQuestion, "a wrong answer brings a new question")
        XCTAssertFalse(app.navigationBars["Settings"].exists)

        app.buttons["parentalGate.cancel"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3), "Cancel goes back to the globe")

        openSettings()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5), "the right answer opens Settings")
    }

    func testSettingsSheetOpensAndCloses() {
        launchAsExplorer()
        openSettings()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings.autoRead").waitForExistence(timeout: 5))
        app.buttons["settings.tryVoice"].tap()
        XCTAssertTrue(scrollTo(element("settings.explorer.Ava")).exists, "explorers are listed for grown-ups")
        XCTAssertTrue(scrollTo(element("settings.privacyPolicy")).exists, "the privacy policy is linked behind the gate")
        XCTAssertTrue(element("settings.support").exists)
        app.buttons["settings.done"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testSettingsChangeEachExplorersReadingLevel() {
        app.launchArguments += ["-explorer", "Ava:girl", "-explorer", "Leo:boy:growing"]
        app.launch()
        XCTAssertTrue(app.buttons["picker.explorer.Ava"].waitForExistence(timeout: 20))
        app.buttons["picker.explorer.Ava"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 20))
        openSettings()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let avaRow = element("settings.readingLevel.Ava")
        XCTAssertTrue(avaRow.waitForExistence(timeout: 5), "reading level is at the top of Settings")
        XCTAssertTrue(avaRow.label.contains("Storyteller"))
        XCTAssertTrue(element("settings.readingLevel.Leo").label.contains("Growing Reader"))

        avaRow.tap()
        let starter = app.buttons["editor.level.starter"]
        XCTAssertTrue(starter.waitForExistence(timeout: 5))
        starter.tap()
        XCTAssertTrue(starter.isSelected)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(avaRow.waitForExistence(timeout: 5))
        XCTAssertTrue(avaRow.label.contains("Starter"), "the new level is saved for Ava")
        XCTAssertTrue(element("settings.readingLevel.Leo").label.contains("Growing Reader"), "Leo keeps his own level")

        app.buttons["settings.done"].tap()
        landAndChoose("country")
        XCTAssertTrue(element("fact.readingLevel").label.contains("Starter"), "Ava's facts now read at Starter")
    }

    func testVoicePickerAndFamilyVoiceRecorder() {
        launchAsExplorer()
        openSettings()
        XCTAssertTrue(element("settings.voice").waitForExistence(timeout: 5))
        element("settings.voice").tap()
        for tone in ["Storyteller", "Bedtime", "Adventure"] {
            XCTAssertTrue(app.buttons["Narrator · \(tone)"].waitForExistence(timeout: 3), "missing \(tone) narrator")
        }
        app.buttons["Narrator · Bedtime"].tap()
        XCTAssertTrue(app.staticTexts["Slow and calm, with long pauses"].waitForExistence(timeout: 3))

        scrollTo(app.buttons["settings.recordVoice"]).tap()
        XCTAssertTrue(app.navigationBars["New family voice"].waitForExistence(timeout: 5))
        let script = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Hello, explorers!")).firstMatch
        XCTAssertTrue(script.waitForExistence(timeout: 3), "the grown-up sees the story to read")
        XCTAssertFalse(app.buttons["voiceRecord.record"].isEnabled, "recording waits for permission")
        element("voiceRecord.consent").switches.firstMatch.tap()
        XCTAssertTrue(app.buttons["voiceRecord.record"].isEnabled)
        XCTAssertFalse(scrollTo(app.buttons["voiceRecord.save"]).isEnabled, "nothing recorded yet")
        app.buttons["voiceRecord.cancel"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    func testVoiceEngineCanBeChosenOnCapableDevices() {
        launchAsExplorer(extraArguments: ["-voiceMemoryGB", "8"])
        openSettings()
        XCTAssertTrue(element("settings.voiceEngine").waitForExistence(timeout: 5))
        XCTAssertFalse(element("settings.voiceLimitation").exists, "nothing to explain on a capable device")
        element("settings.voiceEngine").tap()
        for title in ["Automatic", "Natural AI voice", "Apple voice"] {
            XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 3), "missing \(title)")
        }
        app.buttons["Apple voice"].tap()
        let help = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Apple's built-in voice reads")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 3), "grown-ups learn how to get a better Apple voice")
        XCTAssertTrue(scrollTo(app.buttons["settings.recordVoice"]).isEnabled, "family voices can still be recorded")
    }

    func testSmallMemoryDeviceReadsWithAppleVoice() {
        launchAsExplorer(extraArguments: ["-voiceMemoryGB", "4"])
        openSettings()
        let limitation = element("settings.voiceLimitation")
        XCTAssertTrue(limitation.waitForExistence(timeout: 5))
        XCTAssertTrue(limitation.label.contains("4 GB"), limitation.label)
        XCTAssertFalse(element("settings.voiceEngine").exists, "no engine to choose on a device that can't run the AI voice")
        XCTAssertFalse(element("settings.retryNaturalVoice").exists, "retrying can't help a hardware limit")
        XCTAssertFalse(scrollTo(app.buttons["settings.recordVoice"]).isEnabled)
        XCTAssertTrue(element("settings.familyVoicesNote").label.contains("can't run"))
        app.buttons["settings.tryVoice"].tap()
        app.buttons["settings.done"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testLowPowerModeReadsWithAppleVoiceUntilItEnds() {
        launchAsExplorer(extraArguments: ["-deviceConditions", "lowPower"])
        openSettings()
        let limitation = element("settings.voiceLimitation")
        XCTAssertTrue(limitation.waitForExistence(timeout: 5))
        XCTAssertTrue(limitation.label.contains("Low Power Mode"), limitation.label)
        XCTAssertTrue(element("settings.voiceEngine").exists, "a capable device can still pick its engine")
        XCTAssertFalse(element("settings.retryNaturalVoice").exists, "it comes back on its own")
        app.buttons["settings.done"].tap()
        XCTAssertTrue(panel("ready").waitForExistence(timeout: 3))
    }

    func testLandscapeLayoutStillWorks() {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        launchAsExplorer()
        XCTAssertTrue(globe.waitForExistence(timeout: 5))
        landAndChoose("country")
        XCTAssertTrue(element("fact.stars").exists)
    }
}
