import XCTest
@testable import GlobeTime

final class ReadingLevelTests: XCTestCase {
    func testLevelsRunFromEasiestToHardest() {
        XCTAssertEqual(ReadingLevel.allCases, [.starter, .early, .growing, .storyteller])
        XCTAssertEqual(ReadingLevel.allCases.map(\.number), [1, 2, 3, 4])
        XCTAssertLessThan(ReadingLevel.starter, .early)
        XCTAssertLessThan(ReadingLevel.growing, .storyteller)
    }

    func testSteppingStopsAtTheEnds() {
        XCTAssertNil(ReadingLevel.starter.easier)
        XCTAssertEqual(ReadingLevel.starter.harder, .early)
        XCTAssertEqual(ReadingLevel.growing.easier, .early)
        XCTAssertEqual(ReadingLevel.growing.harder, .storyteller)
        XCTAssertNil(ReadingLevel.storyteller.harder)
    }

    func testNewerReadersGetBiggerLetters() {
        let sizes = ReadingLevel.allCases.map(\.captionSize)
        XCTAssertEqual(sizes, sizes.sorted(by: >))
    }

    func testEveryLevelDescribesItselfForGrownUps() {
        for level in ReadingLevel.allCases {
            XCTAssertFalse(level.title.isEmpty)
            XCTAssertFalse(level.audience.isEmpty)
            XCTAssertTrue(level.lexileBand.hasSuffix("L") || level.lexileBand.hasSuffix("up"), level.lexileBand)
            XCTAssertTrue(level.sample.contains("Eiffel Tower"))
        }
        let sampleLengths = ReadingLevel.allCases.map(\.sample.count)
        XCTAssertEqual(sampleLengths, sampleLengths.sorted(), "samples get longer as levels get harder")
    }

    func testFactTextAtEachLevel() {
        let fact = Fact(topic: .food, text: "Original read-aloud text.",
                        levels: LeveledText(starter: "Starter text.", early: "Early text.", growing: "Growing text."))
        XCTAssertEqual(fact.text(at: .starter), "Starter text.")
        XCTAssertEqual(fact.text(at: .early), "Early text.")
        XCTAssertEqual(fact.text(at: .growing), "Growing text.")
        XCTAssertEqual(fact.text(at: .storyteller), "Original read-aloud text.")
    }

    func testFactsWithoutLevelsFallBackToTheOriginal() {
        let fact = Fact(topic: .food, text: "Original read-aloud text.")
        for level in ReadingLevel.allCases {
            XCTAssertEqual(fact.text(at: level), "Original read-aloud text.")
        }
    }

    func testDecodesFactsWithAndWithoutLevels() throws {
        let json = """
        [{ "topic": "food", "text": "Plain." },
         { "topic": "fun", "text": "Leveled.", "levels": { "starter": "S.", "early": "E.", "growing": "G." } }]
        """
        let facts = try JSONDecoder().decode([Fact].self, from: Data(json.utf8))
        XCTAssertNil(facts[0].levels)
        XCTAssertEqual(facts[1].text(at: .starter), "S.")
        XCTAssertEqual(facts[1].text(at: .growing), "G.")
    }

    func testExplorersSavedBeforeReadingLevelsKeepTheOriginalText() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "name": "Leo", "avatar": "boy", "createdAt": 0}
        """
        let profile = try JSONDecoder().decode(ExplorerProfile.self, from: Data(json.utf8))
        XCTAssertEqual(profile.name, "Leo")
        XCTAssertEqual(profile.readingLevel, .storyteller)
    }

    func testExplorerReadingLevelRoundTrips() throws {
        let profile = ExplorerProfile(id: UUID(), name: "Ava", avatar: .girl, createdAt: Date(timeIntervalSince1970: 0),
                                      readingLevel: .starter)
        let decoded = try JSONDecoder().decode(ExplorerProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(decoded, profile)
    }
}
