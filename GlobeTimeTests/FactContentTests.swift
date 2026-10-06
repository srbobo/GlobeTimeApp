import XCTest
@testable import GlobeTime

/// Guards the shipped content: every place has 25 well-formed, kid-appropriate facts.
/// Mirrors Scripts/validate_facts.py so the rules are enforced in both places.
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
}
