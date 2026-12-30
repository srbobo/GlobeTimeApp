import Foundation

/// A lightweight description of a place that has a fact file.
struct CatalogEntry: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let level: GeoLevel
    let parentId: String?
    let usesArticle: Bool

    /// "the United States", "France", "the Pacific Ocean".
    var nameWithArticle: String {
        usesArticle ? "the \(name)" : name
    }

    /// "the United States" at the start of a sentence becomes "The United States".
    var capitalizedNameWithArticle: String {
        guard usesArticle else { return name }
        return "The \(name)"
    }
}

extension CatalogEntry {
    /// "the Caribbean Sea" in English; other languages name places bare, so templates never need an article.
    static func withArticle(_ name: String) -> String {
        AppLanguage.current == .english ? "the \(name)" : name
    }
}

/// Every place in the game, keyed by id. Loaded from `Resources/Geo/catalog.json`.
struct PlaceCatalog: Sendable {
    let entries: [String: CatalogEntry]

    init(entries: [CatalogEntry]) {
        self.entries = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    }

    subscript(id: String) -> CatalogEntry? {
        entries[id]
    }

    var count: Int { entries.count }

    func entries(of level: GeoLevel) -> [CatalogEntry] {
        entries.values.filter { $0.level == level }.sorted { $0.id < $1.id }
    }

    /// Walks `parentId` links up to the root. Returns [self, parent, grandparent, ...].
    func ancestry(of id: String) -> [CatalogEntry] {
        var chain: [CatalogEntry] = []
        var current = entries[id]
        var guardCount = 0
        while let entry = current, guardCount < 10 {
            chain.append(entry)
            current = entry.parentId.flatMap { entries[$0] }
            guardCount += 1
        }
        return chain
    }

    private struct File: Decodable {
        let places: [CatalogEntry]
    }

    static func load(from data: Data) throws -> PlaceCatalog {
        let file = try JSONDecoder().decode(File.self, from: data)
        return PlaceCatalog(entries: file.places)
    }
}
