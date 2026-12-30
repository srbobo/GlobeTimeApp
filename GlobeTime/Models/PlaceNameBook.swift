import Foundation

/// Place, capital and greeting-language names in one language, from `Resources/L10n/names-<lang>.json`.
/// English needs no book: the catalog and overview files are already English.
struct PlaceNameBook: Codable, Sendable, Equatable {
    let language: String
    /// Catalog id → name, e.g. "country-deu" → "Alemania".
    let places: [String: String]
    /// Country id → capitals, in the same order as `country_overviews.json`.
    let capitals: [String: [String]]
    /// English language name (as in the overview file) → its name in this language, e.g. "French" → "francés".
    let languages: [String: String]

    static func load(from data: Data) throws -> PlaceNameBook {
        try JSONDecoder().decode(PlaceNameBook.self, from: data)
    }

    /// Nil for English, or when the book is missing from the bundle (the app then stays in English names).
    static func load(for language: AppLanguage, from bundle: Bundle) -> PlaceNameBook? {
        guard let prefix = language.contentPrefix,
              let url = bundle.url(forResource: "names-\(prefix)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? load(from: data)
    }
}

extension CatalogEntry {
    /// The same place with its name in `names`. Translated names never take the English "the".
    func localized(_ names: PlaceNameBook?) -> CatalogEntry {
        guard let names, let name = names.places[id] else { return self }
        return CatalogEntry(id: id, name: name, level: level, parentId: parentId, usesArticle: false)
    }
}

extension PlaceCatalog {
    func localized(_ names: PlaceNameBook?) -> PlaceCatalog {
        guard names != nil else { return self }
        return PlaceCatalog(entries: entries.values.map { $0.localized(names) })
    }
}

extension WorldAtlas {
    /// The same map with every place named in `names`; shapes and ids are unchanged.
    func localized(_ names: PlaceNameBook?) -> WorldAtlas {
        guard names != nil else { return self }
        return WorldAtlas(countries: countries, states: states, waterBodies: waterBodies, cities: cities,
                          catalog: catalog.localized(names))
    }
}

extension CountryOverview {
    /// Capitals and the greeting's language in `names`. The sound-it-out spelling is written for English
    /// readers, so other languages show only the greeting and its own script.
    func localized(_ names: PlaceNameBook?) -> CountryOverview {
        guard let names else { return self }
        let translatedCapitals = names.capitals[id].flatMap { $0.count == capitals.count ? $0 : nil } ?? capitals
        let greeting = hello.map {
            Greeting(word: $0.word, language: names.languages[$0.language] ?? $0.language, sayIt: nil, script: $0.script)
        }
        return CountryOverview(id: id, flag: flag, capitals: translatedCapitals, hello: greeting)
    }
}

extension CountryOverviewBook {
    func localized(_ names: PlaceNameBook?) -> CountryOverviewBook {
        guard names != nil else { return self }
        return CountryOverviewBook(overviews: overviews.values.map { $0.localized(names) })
    }
}
