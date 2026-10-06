import Foundation

/// A city with a fact file, decoded from `Resources/Geo/cities.json`.
struct City: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let countryId: String
    let stateId: String?
    let lat: Double
    let lon: Double
    let isCapital: Bool

    var coordinate: GeoCoordinate {
        GeoCoordinate(latitude: lat, longitude: lon)
    }

    private struct File: Decodable {
        let cities: [City]
    }

    static func loadAll(from data: Data) throws -> [City] {
        try JSONDecoder().decode(File.self, from: data).cities
    }
}
