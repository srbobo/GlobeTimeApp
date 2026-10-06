import XCTest
@testable import GlobeTime

@MainActor
final class GameSessionTests: XCTestCase {
    private var store: InMemoryStore!
    private var speaker: SilentSpeaker!
    private var session: GameSession!

    override func setUp() async throws {
        store = InMemoryStore()
        speaker = SilentSpeaker()
        session = makeSession()
    }

    private func makeSession(places: [Place]? = nil) -> GameSession {
        let catalog = TestAtlas.shared.catalog
        let repository: FactProviding
        if let places {
            repository = StaticFactRepository(places: places)
        } else {
            // Synthesize 25 facts for every catalog entry so tests do not depend on shipped content.
            repository = StaticFactRepository(places: catalog.entries.values.map {
                makePlace(id: $0.id, name: $0.name, level: $0.level, parentId: $0.parentId)
            })
        }
        return GameSession(resolver: TestAtlas.resolver, facts: repository, speaker: speaker,
                           settings: AppSettings(store: store), store: store,
                           generator: SeededRandomNumberGenerator(seed: 11))
    }

    func testStartsReady() {
        XCTAssertEqual(session.phase, .ready)
        XCTAssertFalse(session.lastLandingWasWater)
    }

    func testLandingOnLandSpeaksGreetingAndOffersLevels() throws {
        var delivered: Landing?
        session.onLanded = { delivered = $0 }
        session.land(at: Spots.kansas)
        let landing = try XCTUnwrap(session.phase.landing)
        XCTAssertEqual(landing.levels.map(\.level), [.continent, .country, .state, .city])
        XCTAssertEqual(delivered, landing)
        XCTAssertEqual(speaker.spokenTexts, ["You landed in Kansas, in the United States!"])
        XCTAssertEqual(session.spokenText, "You landed in Kansas, in the United States!")
    }

    func testGreetingsForDifferentLandings() {
        let resolver = TestAtlas.resolver
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.paris, allowWater: true)), "You landed in France!")
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.midPacific, allowWater: true)),
                       "Splash! You landed in the Pacific Ocean.")
        XCTAssertEqual(session.greeting(for: resolver.resolve(Spots.caribbean, allowWater: true)),
                       "Splash! You landed in the Caribbean Sea, part of the Atlantic Ocean.")
        let nudged = resolver.resolve(Spots.gulfOfGuinea, allowWater: false)
        XCTAssertTrue(session.greeting(for: nudged).hasPrefix("Splash! We were just in the water"))
    }

    func testTwoWaterLandingsInARowAreNotAllowed() throws {
        session.land(at: Spots.midPacific)
        XCTAssertTrue(try XCTUnwrap(session.phase.landing).isWater)
        XCTAssertTrue(session.lastLandingWasWater)
        XCTAssertEqual(store.bool(forKey: GameSession.lastLandingWasWaterKey), true)

        session.land(at: Spots.midAtlantic)
        let second = try XCTUnwrap(session.phase.landing)
        XCTAssertFalse(second.isWater, "the second water landing must hop to land")
        XCTAssertTrue(second.wasNudgedToLand)
        XCTAssertFalse(session.lastLandingWasWater)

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

    func testChoosingALevelTellsAFactAndSpeaksIt() throws {
        session.land(at: Spots.paris)
        let country = try XCTUnwrap(session.phase.landing?.entry(for: .country))
        session.choose(country)
        guard case .fact(_, let entry, let fact) = session.phase else { return XCTFail("expected fact phase") }
        XCTAssertEqual(entry.id, "country-fra")
        XCTAssertTrue(fact.text.contains("France"))
        XCTAssertEqual(speaker.spokenTexts.last, fact.text)
        XCTAssertEqual(session.heardCount(for: entry), 1)
    }

    func testAnotherFactIsDifferentAndRepeatSpeaksSameText() throws {
        session.land(at: Spots.paris)
        session.choose(try XCTUnwrap(session.phase.landing?.entry(for: .city)))
        guard case .fact(_, _, let first) = session.phase else { return XCTFail() }
        session.anotherFact()
        guard case .fact(_, let entry, let second) = session.phase else { return XCTFail() }
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(session.heardCount(for: entry), 2)
        session.repeatFact()
        XCTAssertEqual(speaker.spokenTexts.suffix(2), [second.text, second.text])
    }

    func testAutoReadOffDoesNotSpeak() throws {
        session.settings.autoRead = false
        session.land(at: Spots.paris)
        session.choose(try XCTUnwrap(session.phase.landing?.entry(for: .country)))
        XCTAssertTrue(speaker.spokenTexts.isEmpty)
        session.repeatFact()
        XCTAssertEqual(speaker.spokenTexts.count, 1, "an explicit tap still reads aloud")
    }

    func testBackToLevelsAndSpinAgain() throws {
        var resetCalls = 0
        session.onReset = { resetCalls += 1 }
        session.land(at: Spots.paris)
        session.choose(try XCTUnwrap(session.phase.landing?.entry(for: .continent)))
        session.backToLevels()
        XCTAssertNotNil(session.phase.landing)
        if case .fact = session.phase { XCTFail("should be back on the level picker") }
        session.spinAgain()
        XCTAssertEqual(session.phase, .ready)
        XCTAssertEqual(resetCalls, 1)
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

    func testCaptionProgressFollowsTheCurrentUtterance() {
        speaker.finishesImmediately = false
        session.land(at: Spots.paris)
        speaker.onProgress?(SpeechProgress(text: "something else", range: NSRange(location: 0, length: 3)))
        XCTAssertNil(session.spokenRange, "progress for a stale utterance is ignored")
        speaker.onProgress?(SpeechProgress(text: "You landed in France!", range: NSRange(location: 4, length: 6)))
        XCTAssertEqual(session.spokenRange, NSRange(location: 4, length: 6))
        XCTAssertTrue(session.isSpeaking)
        speaker.finish()
        XCTAssertFalse(session.isSpeaking)
        XCTAssertNil(session.spokenRange)
    }

    func testMissingContentIsReportedGently() throws {
        let sparse = makeSession(places: [])
        sparse.land(at: Spots.paris)
        sparse.choose(try XCTUnwrap(sparse.phase.landing?.entry(for: .country)))
        XCTAssertNotNil(sparse.phase.landing)
        XCTAssertEqual(sparse.contentProblem, "The facts for France are still being written.")
    }

    func testResetProgressClearsHeardCounts() throws {
        session.land(at: Spots.paris)
        let entry = try XCTUnwrap(session.phase.landing?.entry(for: .country))
        session.choose(entry)
        XCTAssertEqual(session.heardCount(for: entry), 1)
        session.resetProgress()
        XCTAssertEqual(session.heardCount(for: entry), 0)
    }
}
