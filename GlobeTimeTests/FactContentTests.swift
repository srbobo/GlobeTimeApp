import XCTest
@testable import GlobeTime

/// Guards the shipped content: every place has 25 well-formed, kid-appropriate facts.
/// Mirrors Scripts/validate_facts.py so the rules are enforced in both places, including the reading-level
/// limits from docs/READING_LEVELS_GUIDE.md for every fact that has easier versions.
final class FactContentTests: XCTestCase {
    private static let repository = BundleFactRepository()
    private static let minimumDistinctTopics = 10
    private static let lengthRange = 40...260
    private static let requiredTopics: [GeoLevel: Set<FactTopic>] = [
        .continent: [.culture, .food, .religion, .population, .landmarks, .language, .geography, .animals],
        .country: [.culture, .food, .religion, .population, .landmarks, .language, .geography],
        .state: [.culture, .food, .religion, .population, .landmarks, .language, .geography],
        .city: [.culture, .food, .religion, .population, .landmarks, .language, .geography],
        .ocean: [.geography, .animals, .science, .history, .fun, .people],
    ]
    private static let bannedPatterns: [(String, String)] = [
        (#"https?://|www\."#, "URL"),
        (#"[*_#`\[\]{}<>|]"#, "markup"),
        (#"\n|\r|\t"#, "line break"),
        (#"\s{2,}"#, "double space"),
        (#"\b(kill|murder|rape|terrorist|genocide|massacre|slaughter)\w*"#, "violent vocabulary"),
        (#"\b(as of|currently|recently|this year|last year|today)\b"#, "time-sensitive wording"),
        (#"\b20[2-9]\d\b"#, "recent year"),
    ]

    /// Limits that keep each easier level inside its approximate Lexile band.
    private struct LevelRule {
        let characters: ClosedRange<Int>
        let wordsPerSentence: Int
        let words: Int
        let sentences: Int
        /// Lowercase words with at least `letters` letters, and how many of them are allowed.
        let longWords: (letters: Int, allowed: Int)?
    }

    private static let levelRules: [(ReadingLevel, LevelRule)] = [
        (.starter, LevelRule(characters: 10...90, wordsPerSentence: 7, words: 14, sentences: 3, longWords: (8, 1))),
        (.early, LevelRule(characters: 20...140, wordsPerSentence: 10, words: 22, sentences: 3, longWords: (9, 2))),
        (.growing, LevelRule(characters: 30...200, wordsPerSentence: 15, words: 32, sentences: 3, longWords: nil)),
    ]

    func testEveryCatalogPlaceHasAFactFile() {
        let catalog = TestAtlas.shared.catalog
        let available = Set(FactContentTests.repository.availablePlaceIds())
        let missing = catalog.entries.keys.filter { !available.contains($0) }.sorted()
        XCTAssertTrue(missing.isEmpty, "missing fact files for: \(missing)")
    }

    func testNoFactFileIsOrphaned() {
        let catalog = TestAtlas.shared.catalog
        let orphans = FactContentTests.repository.availablePlaceIds().filter { catalog[$0] == nil }
        XCTAssertTrue(orphans.isEmpty, "fact files without catalog entries: \(orphans)")
    }

    func testEveryFactFileIsWellFormed() throws {
        let catalog = TestAtlas.shared.catalog
        var problems: [String] = []
        for id in FactContentTests.repository.availablePlaceIds() {
            let place: Place
            do {
                place = try FactContentTests.repository.place(id: id)
            } catch {
                problems.append("\(id): \(error)")
                continue
            }
            problems += validate(place, against: catalog[id])
        }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) content problem(s):\n" + problems.prefix(40).joined(separator: "\n"))
    }

    func testEveryFactHasAllReadingLevels() throws {
        var missing: [String] = []
        for id in FactContentTests.repository.availablePlaceIds() {
            let place = try FactContentTests.repository.place(id: id)
            for (index, fact) in place.facts.enumerated() where fact.levels == nil {
                missing.append("\(id) #\(index + 1)")
            }
        }
        XCTAssertTrue(missing.isEmpty, "\(missing.count) fact(s) without reading levels: \(missing.prefix(20))")
    }

    func testLevelRulesMatchTheGuideExamples() {
        let place = Place(id: "country-fra", name: "France", level: .country, parentId: nil, facts: [
            Fact(topic: .landmarks, text: ReadingLevel.storyteller.sample,
                 levels: LeveledText(starter: ReadingLevel.starter.sample, early: ReadingLevel.early.sample,
                                     growing: ReadingLevel.growing.sample)),
        ])
        XCTAssertEqual(levelProblems(in: place), [])
        let tooHard = Place(id: "country-fra", name: "France", level: .country, parentId: nil, facts: [
            Fact(topic: .landmarks, text: ReadingLevel.storyteller.sample,
                 levels: LeveledText(starter: ReadingLevel.growing.sample,
                                     early: "The tower is extraordinarily, magnificently, wonderfully tall.",
                                     growing: ReadingLevel.storyteller.sample)),
        ])
        let problems = levelProblems(in: tooHard)
        for level in ["starter", "early", "growing"] {
            XCTAssertTrue(problems.contains { $0.contains("[\(level)]") }, "\(level) should be too hard: \(problems)")
        }
    }

    func testMissingFactFileThrowsAHelpfulError() {
        XCTAssertThrowsError(try FactContentTests.repository.place(id: "country-nowhere")) { error in
            XCTAssertEqual(error as? FactRepositoryError, .missingFactFile("country-nowhere"))
        }
    }

    func testRepositoryCachesDecodedPlaces() throws {
        let repository = BundleFactRepository()
        guard let id = repository.availablePlaceIds().first else { return XCTFail("no content") }
        let first = try repository.place(id: id)
        let second = try repository.place(id: id)
        XCTAssertEqual(first, second)
    }

    func testStaticRepositoryServesInjectedPlaces() throws {
        let repository = StaticFactRepository(places: [makePlace(id: "x")])
        XCTAssertEqual(try repository.place(id: "x").name, "Testland")
        XCTAssertThrowsError(try repository.place(id: "y"))
    }

    // MARK: - Rules

    private func validate(_ place: Place, against entry: CatalogEntry?) -> [String] {
        var problems: [String] = []
        let tag = place.id
        if let entry {
            if entry.name != place.name { problems.append("\(tag): name \(place.name) should be \(entry.name)") }
            if entry.level != place.level { problems.append("\(tag): level mismatch") }
            if entry.parentId != place.parentId { problems.append("\(tag): parent mismatch") }
        }
        if place.facts.count != Place.expectedFactCount {
            problems.append("\(tag): \(place.facts.count) facts, expected \(Place.expectedFactCount)")
        }
        var texts: Set<String> = []
        var prefixes: Set<String> = []
        var didYouKnow = 0
        for (index, fact) in place.facts.enumerated() {
            let factTag = "\(tag) #\(index + 1)"
            if !FactContentTests.lengthRange.contains(fact.text.count) {
                problems.append("\(factTag): length \(fact.text.count)")
            }
            if let last = fact.text.last, !".!?".contains(last) {
                problems.append("\(factTag): must end with punctuation")
            }
            if fact.text != fact.text.trimmingCharacters(in: .whitespacesAndNewlines) {
                problems.append("\(factTag): leading/trailing whitespace")
            }
            for (pattern, reason) in FactContentTests.bannedPatterns
            where fact.text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil {
                problems.append("\(factTag): \(reason)")
            }
            let lowered = fact.text.lowercased()
            if !texts.insert(lowered).inserted { problems.append("\(factTag): duplicate text") }
            if !prefixes.insert(String(lowered.prefix(30))).inserted { problems.append("\(factTag): repeated opening") }
            if lowered.hasPrefix("did you know") { didYouKnow += 1 }
        }
        if didYouKnow > 3 { problems.append("\(tag): too many 'Did you know' openers") }
        problems += levelProblems(in: place)
        let topics = Set(place.facts.map(\.topic))
        if topics.count < FactContentTests.minimumDistinctTopics {
            problems.append("\(tag): only \(topics.count) distinct topics")
        }
        if let required = FactContentTests.requiredTopics[place.level] {
            let missing = required.subtracting(topics)
            if !missing.isEmpty { problems.append("\(tag): missing topics \(missing.map(\.rawValue).sorted())") }
        }
        return problems
    }

    private func levelProblems(in place: Place) -> [String] {
        var problems: [String] = []
        var seen: [ReadingLevel: Set<String>] = [:]
        for (index, fact) in place.facts.enumerated() where fact.levels != nil {
            for (level, rule) in FactContentTests.levelRules {
                let text = fact.text(at: level)
                let tag = "\(place.id) #\(index + 1) [\(level.rawValue)]"
                problems += levelProblems(text, rule: rule, tag: tag)
                if text == fact.text { problems.append("\(tag): same as the original") }
                if !seen[level, default: []].insert(text.lowercased()).inserted { problems.append("\(tag): duplicate") }
            }
        }
        return problems
    }

    private func levelProblems(_ text: String, rule: LevelRule, tag: String) -> [String] {
        var problems: [String] = []
        if !rule.characters.contains(text.count) { problems.append("\(tag): length \(text.count)") }
        if let last = text.last, !".!?".contains(last) { problems.append("\(tag): must end with punctuation") }
        for (pattern, reason) in FactContentTests.bannedPatterns
        where text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil {
            problems.append("\(tag): \(reason)")
        }
        // A sentence ends at a word ending in . ! or ? (double spaces are already banned), except a title
        // ("Mr.") or a period before a lowercase word ("T. rex").
        let words = text.split(separator: " ")
        var sentenceLengths: [Int] = [0]
        for (index, word) in words.enumerated() {
            sentenceLengths[sentenceLengths.count - 1] += 1
            let isTitle = word.wholeMatch(of: /(?:Mr|Mrs|Ms|Dr)\./) != nil
            let nextIsLowercase = index + 1 < words.count && words[index + 1].first?.isLowercase == true
            if let last = word.last, ".!?".contains(last), !isTitle, !nextIsLowercase { sentenceLengths.append(0) }
        }
        sentenceLengths.removeAll { $0 == 0 }
        if sentenceLengths.count > rule.sentences { problems.append("\(tag): \(sentenceLengths.count) sentences") }
        for length in sentenceLengths where length > rule.wordsPerSentence {
            problems.append("\(tag): a sentence has \(length) words")
        }
        if words.count > rule.words { problems.append("\(tag): \(words.count) words") }
        if let long = rule.longWords {
            let longWords = words.map { $0.filter(\.isLetter) }.filter { word in
                word.count >= long.letters && word.first?.isLowercase == true
            }
            if longWords.count > long.allowed { problems.append("\(tag): long words \(longWords)") }
        }
        return problems
    }
}
