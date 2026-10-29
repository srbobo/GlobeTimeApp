import XCTest
@testable import GlobeTime

@MainActor
final class GameSessionTests: XCTestCase {
    private var store: InMemoryStore!
    private var speaker: SilentSpeaker!
    private var profiles: ProfileStore!
    private var session: GameSession!
    private var today = Date(timeIntervalSince1970: 1_791_331_200) // 2026-10-07 00:00 UTC
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    override func setUp() async throws {
        store = InMemoryStore()
        speaker = SilentSpeaker()
        profiles = ProfileStore(store: store)
        profiles.createProfile(name: "Ava", avatar: .girl)
        session = makeSession()
    }

    private func makeSession(places: [Place]? = nil) -> GameSession {
        let catalog = TestAtlas.shared.catalog
        // Synthesize 25 facts for every catalog entry so tests do not depend on shipped content.
        let repository = StaticFactRepository(places: places ?? catalog.entries.values.map {
            makePlace(id: $0.id, name: $0.name, level: $0.level, parentId: $0.parentId)
        })
        return GameSession(resolver: TestAtlas.resolver, facts: repository, speaker: speaker,
                           settings: AppSettings(store: store), profiles: profiles, store: store,
                           generator: SeededRandomNumberGenerator(seed: 11),
                           now: { [unowned self] in self.today }, calendar: calendar)
    }

    private func landAndChoose(_ level: GeoLevel, at spot: GeoCoordinate = Spots.paris) throws -> (CatalogEntry, Fact, Int) {
        session.land(at: spot)
        session.choose(try XCTUnwrap(session.phase.landing?.entry(for: level)))
        guard case .fact(_, let entry, let fact, let index) = session.phase else {
            XCTFail("expected a fact")
            throw XCTSkip("no fact")
        }
        return (entry, fact, index)
    }

    func testStartsReady() {
        XCTAssertEqual(session.phase, .ready)
        XCTAssertFalse(session.lastLandingWasWater)
        XCTAssertEqual(session.explorerName, "Ava")
    }

    func testLandingOnLandSpeaksGreetingAndOffersLevels() throws {
        var delivered: Landing?
        session.onLanded = { delivered = $0 }
        session.land(at: Spots.kansas)
        let landing = try XCTUnwrap(session.phase.landing)
        XCTAssertEqual(landing.levels.map(\.level), [.continent, .country, .state, .city])
        XCTAssertEqual(delivered, landing)
        XCTAssertEqual(speaker.spokenTexts, ["You landed in Kansas, in the United States!"])
    }

    func testGreetingsForDifferentLandings() {
        let resolver = TestAtlas.resolver
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.paris, allowWater: true)), "You landed in France!")
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.midPacific, allowWater: true)),
                       "Splash! You landed in the Pacific Ocean.")
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.caribbean, allowWater: true)),
                       "Splash! You landed in the Caribbean Sea, part of the Atlantic Ocean.")
        XCTAssertTrue(session.greeting(for: resolver.resolve(Spots.gulfOfGuinea, allowWater: false))
            .hasPrefix("Splash! We were just in the water"))
    }

    func testTwoWaterLandingsInARowAreNotAllowed() throws {
        session.land(at: Spots.midPacific)
        XCTAssertTrue(try XCTUnwrap(session.phase.landing).isWater)
        session.land(at: Spots.midAtlantic)
        let second = try XCTUnwrap(session.phase.landing)
        XCTAssertFalse(second.isWater)
        XCTAssertTrue(second.wasNudgedToLand)
        session.land(at: Spots.midAtlantic)
        XCTAssertTrue(try XCTUnwrap(session.phase.landing).isWater, "water is allowed again after a land landing")
    }

    func testWaterRuleSurvivesRestart() throws {
        session.land(at: Spots.midPacific)
        let restarted = makeSession()
        XCTAssertTrue(restarted.lastLandingWasWater)
        restarted.land(at: Spots.indianOcean)
        XCTAssertFalse(try XCTUnwrap(restarted.phase.landing).isWater)
    }

    func testChoosingALevelTellsOneFactAndCountsTheView() throws {
        let (entry, fact, index) = try landAndChoose(.country)
        XCTAssertEqual(entry.id, "country-fra")
        XCTAssertEqual(speaker.spokenTexts.last, fact.text)
        XCTAssertEqual(session.views(of: entry, index: index), 1)
        XCTAssertEqual(profiles.activeProgress.lastFactIndex["country-fra"], index)
    }

    func testOnlyOneFactPerSpin() throws {
        let (_, fact, _) = try landAndChoose(.country)
        let city = try XCTUnwrap(session.phase.landing?.entry(for: .city))
        session.choose(city)
        guard case .fact(_, let entry, let stillShowing, _) = session.phase else { return XCTFail("expected a fact") }
        XCTAssertEqual(entry.id, "country-fra", "a second level cannot be picked until the next spin")
        XCTAssertEqual(stillShowing, fact)
        XCTAssertEqual(profiles.activeProgress.factsSeenCount, 1)
    }

    func testStarsGrowAcrossSpins() throws {
        // Force the same fact by giving the place a single fact.
        let onlyFact = makePlace(id: "country-fra", name: "France", count: 1)
        let europe = makePlace(id: "continent-europe", name: "Europe", level: .continent, parentId: nil)
        let paris = makePlace(id: "city-paris", name: "Paris", level: .city, parentId: "country-fra")
        session = makeSession(places: [onlyFact, europe, paris])
        for expected in 1...3 {
            let (entry, _, index) = try landAndChoose(.country)
            XCTAssertEqual(session.views(of: entry, index: index), expected)
            session.spinAgain()
        }
        XCTAssertEqual(profiles.activeProgress.masteredFacts, [FactRef(placeId: "country-fra", index: 0)])
    }

    func testRepeatSpeaksTheSameFactWithoutCountingAnotherView() throws {
        let (entry, fact, index) = try landAndChoose(.city)
        session.repeatFact()
        XCTAssertEqual(speaker.spokenTexts.suffix(2), [fact.text, fact.text])
        XCTAssertEqual(session.views(of: entry, index: index), 1)
    }

    func testAutoReadOffDoesNotSpeak() throws {
        session.settings.autoRead = false
        _ = try landAndChoose(.country)
        XCTAssertTrue(speaker.spokenTexts.isEmpty)
        session.repeatFact()
        XCTAssertEqual(speaker.spokenTexts.count, 1, "an explicit tap still reads aloud")
    }

    // MARK: - Reading levels

    private func useLeveledFacts() {
        let catalog = TestAtlas.shared.catalog
        session = makeSession(places: catalog.entries.values.map {
            makePlace(id: $0.id, name: $0.name, level: $0.level, parentId: $0.parentId, leveled: true)
        })
    }

    func testFactsReadAtTheExplorersLevel() throws {
        useLeveledFacts()
        profiles.setActiveReadingLevel(.early)
        let (_, fact, _) = try landAndChoose(.country)
        XCTAssertEqual(session.readingLevel, .early)
        XCTAssertEqual(session.factText, fact.text(at: .early))
        XCTAssertTrue(try XCTUnwrap(session.factText).hasPrefix("Early fact"))
        XCTAssertEqual(speaker.spokenTexts.last, session.factText)
        session.repeatFact()
        XCTAssertEqual(speaker.spokenTexts.suffix(2), [fact.text(at: .early), fact.text(at: .early)])
    }

    func testEasierAndHarderRereadTheFactAndStickForTheNextOne() throws {
        useLeveledFacts()
        let (_, fact, _) = try landAndChoose(.country)
        XCTAssertEqual(session.factText, fact.text, "new explorers start at the original text")
        session.readEasier()
        session.readEasier()
        XCTAssertEqual(session.readingLevel, .early)
        XCTAssertEqual(speaker.spokenTexts.last, fact.text(at: .early))
        XCTAssertEqual(profiles.activeProfile?.readingLevel, .early, "saved for this explorer")

        session.spinAgain()
        let (_, next, _) = try landAndChoose(.city)
        XCTAssertEqual(session.factText, next.text(at: .early))
        session.readHarder()
        XCTAssertEqual(session.factText, next.text(at: .growing))
    }

    func testReadingLevelStopsAtTheEnds() throws {
        useLeveledFacts()
        _ = try landAndChoose(.country)
        session.readHarder()
        XCTAssertEqual(session.readingLevel, .storyteller)
        for _ in 0..<5 { session.readEasier() }
        XCTAssertEqual(session.readingLevel, .starter)
        let spokenCount = speaker.spokenTexts.count
        session.readEasier()
        XCTAssertEqual(speaker.spokenTexts.count, spokenCount, "no reread when nothing changed")
    }

    func testChangingLevelWithAutoReadOffStaysQuiet() throws {
        useLeveledFacts()
        session.settings.autoRead = false
        _ = try landAndChoose(.country)
        session.readEasier()
        XCTAssertEqual(session.readingLevel, .growing)
        XCTAssertTrue(speaker.spokenTexts.isEmpty)
        XCTAssertFalse(session.isSpeaking)
    }

    func testChangingLevelBetweenFactsOnlySavesIt() {
        session.changeReadingLevel(to: .starter)
        XCTAssertEqual(profiles.activeProfile?.readingLevel, .starter)
        XCTAssertNil(session.factText)
        XCTAssertTrue(speaker.spokenTexts.isEmpty)
    }

    func testEachExplorerKeepsTheirOwnLevel() throws {
        let ava = try XCTUnwrap(profiles.activeProfile)
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy, readingLevel: .early))
        XCTAssertEqual(session.readingLevel, .early)
        session.readEasier()
        profiles.select(ava.id)
        XCTAssertEqual(session.readingLevel, .storyteller)
        profiles.select(leo.id)
        XCTAssertEqual(session.readingLevel, .starter)
    }

    func testSpinAgainResetsTheGlobe() throws {
        var resets = 0
        session.onReset = { resets += 1 }
        _ = try landAndChoose(.continent)
        session.spinAgain()
        XCTAssertEqual(session.phase, .ready)
        XCTAssertEqual(resets, 1)
        XCTAssertFalse(session.isSpeaking)
    }

    func testSpinningPhaseAndRestingWithoutLanding() {
        session.globeStartedSpinning()
        XCTAssertTrue(session.phase.isSpinning)
        session.globeStoppedOnItsOwn()
        XCTAssertEqual(session.phase, .ready)
        session.land(at: Spots.paris)
        session.globeStoppedOnItsOwn()
        XCTAssertNotNil(session.phase.landing, "resting after a landing keeps the landing")
    }

    func testFirstFactOfTheDayStartsAStreakAndCheers() throws {
        XCTAssertEqual(session.streak.current, 0)
        _ = try landAndChoose(.country)
        XCTAssertEqual(session.streak.current, 1)
        XCTAssertEqual(session.streakCheer, "You explored today, Ava! Come back tomorrow to start a streak.")
        session.clearStreakCheer()
        session.spinAgain()
        _ = try landAndChoose(.city)
        XCTAssertNil(session.streakCheer, "only the first activity of a day cheers")
    }

    func testStreakGrowsOnConsecutiveDays() throws {
        _ = try landAndChoose(.country)
        session.spinAgain()
        today = today.addingTimeInterval(86_400)
        _ = try landAndChoose(.country)
        XCTAssertEqual(session.streak.current, 2)
        XCTAssertEqual(session.streakCheer, "2 days in a row! Great exploring, Ava!")
        XCTAssertEqual(session.recentDays(count: 2).map(\.isActive), [true, true])
    }

    func testCaptionProgressFollowsTheCurrentUtterance() {
        speaker.finishesImmediately = false
        session.land(at: Spots.paris)
        speaker.onProgress?(SpeechProgress(text: "something else", range: NSRange(location: 0, length: 3)))
        XCTAssertNil(session.spokenRange, "progress for a stale utterance is ignored")
        speaker.onProgress?(SpeechProgress(text: "You landed in France!", range: NSRange(location: 4, length: 6)))
        XCTAssertEqual(session.spokenRange, NSRange(location: 4, length: 6))
        speaker.finish()
        XCTAssertFalse(session.isSpeaking)
        XCTAssertNil(session.spokenRange)
    }

    func testMissingContentIsReportedGently() throws {
        session = makeSession(places: [])
        session.land(at: Spots.paris)
        session.choose(try XCTUnwrap(session.phase.landing?.entry(for: .country)))
        XCTAssertNotNil(session.phase.landing)
        XCTAssertEqual(session.contentProblem, "The facts for France are still being written.")
        XCTAssertEqual(session.streak.current, 0, "no fact heard, so no streak day")
    }

    func testQuizIsLockedUntilAFactHasThreeStars() {
        XCTAssertEqual(session.makeQuiz().state, .locked)
        profiles.updateActiveProgress { progress in
            for index in 0..<4 {
                progress.factViews[FactRef(placeId: "country-fra", index: index).key] = 3
            }
        }
        let quiz = session.makeQuiz()
        XCTAssertEqual(quiz.state, .asking)
        XCTAssertEqual(quiz.total, 4)
        XCTAssertTrue(quiz.questions.allSatisfy { $0.answer.id == "country-fra" })
    }

    func testQuizAnswersAreLoggedForTheExplorer() throws {
        profiles.updateActiveProgress { $0.factViews[FactRef(placeId: "country-jpn", index: 2).key] = 3 }
        let quiz = session.makeQuiz()
        quiz.start()
        quiz.answer(try XCTUnwrap(quiz.current?.answer))
        quiz.next()
        XCTAssertEqual(quiz.state, .finished)
        let progress = profiles.activeProgress
        XCTAssertEqual(progress.quizQuestionsAnswered, 1)
        XCTAssertEqual(progress.quizAnswersCorrect, 1)
        XCTAssertEqual(progress.quizzesPlayed, 1)
        XCTAssertEqual(session.streak.current, 1, "quiz play counts as exploring today")
    }

    func testSwitchExplorerSignsOutAndResets() throws {
        _ = try landAndChoose(.country)
        session.switchExplorer()
        XCTAssertNil(profiles.activeProfile)
        XCTAssertEqual(session.phase, .ready)
        XCTAssertNil(session.streakCheer)
    }

    func testResetProgressClearsStars() throws {
        let (entry, _, index) = try landAndChoose(.country)
        session.resetProgress()
        XCTAssertEqual(session.views(of: entry, index: index), 0)
    }
}
