import XCTest
@testable import GlobeTime

final class ExplorerProfileTests: XCTestCase {
    func testNamesAreTidiedAndCapped() {
        XCTAssertEqual(ExplorerProfile.cleanedName("  Ava  "), "Ava")
        XCTAssertEqual(ExplorerProfile.cleanedName("Mary   Kate"), "Mary Kate")
        XCTAssertEqual(ExplorerProfile.cleanedName("Line\nBreak"), "Line Break")
        XCTAssertNil(ExplorerProfile.cleanedName("   "))
        XCTAssertNil(ExplorerProfile.cleanedName(""))
        let long = ExplorerProfile.cleanedName(String(repeating: "a", count: 40))
        XCTAssertEqual(long?.count, ExplorerProfile.maxNameLength)
    }

    func testAvatarKindsAreTheTwoExplorers() {
        XCTAssertEqual(AvatarKind.allCases, [.boy, .girl])
        XCTAssertEqual(AvatarKind.boy.title, "Boy Explorer")
        XCTAssertEqual(AvatarKind.girl.title, "Girl Explorer")
    }

    func testFactRefKeysRoundTrip() {
        let ref = FactRef(placeId: "city-washington-d-c", index: 12)
        XCTAssertEqual(ref.key, "city-washington-d-c#12")
        XCTAssertEqual(FactRef(key: ref.key), ref)
        XCTAssertNil(FactRef(key: "no-hash"))
        XCTAssertNil(FactRef(key: "#3"))
        XCTAssertNil(FactRef(key: "country-fra#-1"))
        XCTAssertNil(FactRef(key: "country-fra#x"))
        XCTAssertLessThan(FactRef(placeId: "a", index: 9), FactRef(placeId: "b", index: 0))
        XCTAssertLessThan(FactRef(placeId: "a", index: 1), FactRef(placeId: "a", index: 2))
    }
}

final class ExplorerProgressTests: XCTestCase {
    func testViewsCountUpAndRememberTheLastFact() {
        var progress = ExplorerProgress()
        let ref = FactRef(placeId: "country-fra", index: 4)
        XCTAssertEqual(progress.views(of: ref), 0)
        XCTAssertEqual(progress.recordView(of: ref), 1)
        XCTAssertEqual(progress.recordView(of: ref), 2)
        XCTAssertEqual(progress.views(placeId: "country-fra", index: 4), 2)
        XCTAssertEqual(progress.lastFactIndex["country-fra"], 4)
        progress.recordView(of: FactRef(placeId: "country-fra", index: 9))
        XCTAssertEqual(progress.lastFactIndex["country-fra"], 9)
    }

    func testMasteryNeedsThreeViews() {
        var progress = ExplorerProgress()
        let almost = FactRef(placeId: "country-jpn", index: 1)
        let mastered = FactRef(placeId: "country-fra", index: 0)
        progress.recordView(of: almost)
        progress.recordView(of: almost)
        for _ in 0..<3 { progress.recordView(of: mastered) }
        XCTAssertEqual(progress.masteredFacts, [mastered])
        XCTAssertEqual(progress.factsInProgress, [almost])
        XCTAssertEqual(progress.masteredCount, 1)
        XCTAssertEqual(progress.factsSeenCount, 2)
        progress.recordView(of: mastered)
        XCTAssertEqual(progress.masteredFacts, [mastered], "a fourth view keeps it mastered")
    }

    func testActivityDaysAreUnique() {
        var progress = ExplorerProgress()
        XCTAssertTrue(progress.recordActivity(dayKey: "2026-10-06"))
        XCTAssertFalse(progress.recordActivity(dayKey: "2026-10-06"))
        XCTAssertTrue(progress.recordActivity(dayKey: "2026-10-07"))
        XCTAssertEqual(progress.activeDays, ["2026-10-06", "2026-10-07"])
    }

    func testQuizTallies() {
        var progress = ExplorerProgress()
        progress.recordQuizAnswer(correct: true)
        progress.recordQuizAnswer(correct: false)
        XCTAssertEqual(progress.quizQuestionsAnswered, 2)
        XCTAssertEqual(progress.quizAnswersCorrect, 1)
    }

    func testCodableRoundTrip() throws {
        var progress = ExplorerProgress()
        progress.recordView(of: FactRef(placeId: "ocean-pacific", index: 3))
        progress.recordActivity(dayKey: "2026-10-06")
        progress.quizzesPlayed = 2
        let data = try JSONEncoder().encode(progress)
        XCTAssertEqual(try JSONDecoder().decode(ExplorerProgress.self, from: data), progress)
    }
}
