import Foundation

/// Supplies a `Place` (with its 25 facts) for a catalog id.
protocol FactProviding: AnyObject, Sendable {
    func place(id: String) throws -> Place
}

enum FactRepositoryError: Error, Equatable {
    case missingFactFile(String)
}

/// Loads `Resources/Facts/<id>.json` lazily and caches decoded places.
final class BundleFactRepository: FactProviding, @unchecked Sendable {
    private let bundle: Bundle
    private let lock = NSLock()
    private var cache: [String: Place] = [:]

    init(bundle: Bundle = .main) {
        self.bundle = bundle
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
        let place = try JSONDecoder().decode(Place.self, from: Data(contentsOf: url))

        lock.lock()
        cache[id] = place
        lock.unlock()
        return place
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
