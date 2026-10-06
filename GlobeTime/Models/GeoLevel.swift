import Foundation

/// The geographic "zoom level" a fact can be about.
enum GeoLevel: String, Codable, CaseIterable, Hashable, Sendable {
    case continent
    case ocean
    case country
    case state
    case city

    /// Short label shown on the level picker chips.
    var title: String {
        switch self {
        case .continent: return "Continent"
        case .ocean: return "Ocean"
        case .country: return "Country"
        case .state: return "State"
        case .city: return "City"
        }
    }

    /// A friendly symbol for the chip (SF Symbols, no bundled artwork needed).
    var symbolName: String {
        switch self {
        case .continent: return "globe.americas.fill"
        case .ocean: return "water.waves"
        case .country: return "flag.fill"
        case .state: return "map.fill"
        case .city: return "building.2.fill"
        }
    }

    /// Order from the biggest area to the smallest, used to sort level chips.
    var sortOrder: Int {
        switch self {
        case .ocean: return 0
        case .continent: return 1
        case .country: return 2
        case .state: return 3
        case .city: return 4
        }
    }
}
