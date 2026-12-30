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
        case .continent: return String(localized: "Continent", comment: "Level chip title")
        case .ocean: return String(localized: "Ocean", comment: "Level chip title; also used for seas")
        case .country: return String(localized: "Country", comment: "Level chip title")
        case .state: return String(localized: "State", comment: "Level chip title; a US state")
        case .city: return String(localized: "City", comment: "Level chip title")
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
