import Foundation

/// Supplies a `Place` (with its 25 facts) for a catalog id.
protocol FactProviding: AnyObject, Sendable {
    func place(id: String) throws -> Place
}

enum FactRepositoryError: Error, Equatable {
    case missingFactFile(String)
}

/// Loads `Resources/Facts/<id>.json` lazily and caches decoded places. In another language it lays the
/// translation from `Facts/<lang>/<lang>-<id>.json` over the English facts (topics stay English), and names
/// the place from the language's name book. Any fact without a translation stays in English.
final class BundleFactRepository: FactProviding, @unchecked Sendable {
    private let bundle: Bundle
    private let language: AppLanguage
    private let names: PlaceNameBook?
    private let lock = NSLock()
    private var cache: [String: Place] = [:]

    init(bundle: Bundle = .main, language: AppLanguage = .english, names: PlaceNameBook? = nil) {
        self.bundle = bundle
        self.language = language
        self.names = names
    }

    func place(id: String) throws -> Place {
        lock.lock()
        if let cached = cache[id] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = bundle.url(forResource: id, withExtension: "json") else {
            throw FactRepositoryError.missingFactFile(id)
        }
        let english = try JSONDecoder().decode(Place.self, from: Data(contentsOf: url))
        let place = english.translated(translation(id: id), names: names)

        lock.lock()
        cache[id] = place
        lock.unlock()
        return place
    }

    /// The place's translation in this repository's language, or nil (English, or not translated yet).
    func translation(id: String) -> PlaceTranslation? {
        guard let prefix = language.contentPrefix,
              let url = bundle.url(forResource: "\(prefix)-\(id)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PlaceTranslation.self, from: data)
    }

    /// Ids of every fact file in the bundle (files named like `country-fra.json`).
    func availablePlaceIds() -> [String] {
        let urls = bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        let prefixes = GeoLevel.allCases.map { $0.rawValue + "-" }
        return urls
            .map { $0.deletingPathExtension().lastPathComponent }
            .filter { name in prefixes.contains { name.hasPrefix($0) } }
            .sorted()
    }
}

/// In-memory provider for tests and previews.
final class StaticFactRepository: FactProviding, @unchecked Sendable {
    private let places: [String: Place]

    init(places: [Place]) {
        self.places = Dictionary(uniqueKeysWithValues: places.map { ($0.id, $0) })
    }

    func place(id: String) throws -> Place {
        guard let place = places[id] else { throw FactRepositoryError.missingFactFile(id) }
        return place
    }
}

/// One place's facts in another language, in the same order as the English file.
struct PlaceTranslation: Codable, Hashable, Sendable {
    struct TranslatedFact: Codable, Hashable, Sendable {
        let text: String
        let levels: LeveledText
    }

    let id: String
    let language: String
    let facts: [TranslatedFact]
}

extension Place {
    /// This place with `translation` laid over its facts and its name from `names`. A translation with the
    /// wrong id or number of facts is ignored, so a half-written file can never mix up facts.
    func translated(_ translation: PlaceTranslation?, names: PlaceNameBook?) -> Place {
        let localizedName = names?.places[id] ?? name
        guard let translation, translation.id == id, translation.facts.count == facts.count else {
            return Place(id: id, name: localizedName, level: level, parentId: parentId, facts: facts)
        }
        let translatedFacts = zip(facts, translation.facts).map { original, translated in
            Fact(topic: original.topic, text: translated.text, levels: translated.levels)
        }
        return Place(id: id, name: localizedName, level: level, parentId: parentId, facts: translatedFacts)
    }
}
