import Foundation

/// Subject area of a fact. Raw values match the JSON content files.
enum FactTopic: String, Codable, CaseIterable, Hashable, Sendable {
    case culture
    case food
    case religion
    case population
    case landmarks
    case language
    case geography
    case history
    case animals
    case sports
    case music
    case people
    case science
    case holidays
    case government
    case fun

    /// Label shown on the fact card badge.
    var title: String {
        switch self {
        case .culture: return "Culture"
        case .food: return "Food & Drink"
        case .religion: return "Religion"
        case .population: return "People & Population"
        case .landmarks: return "Landmarks"
        case .language: return "Language"
        case .geography: return "Geography"
        case .history: return "History"
        case .animals: return "Animals"
        case .sports: return "Sports"
        case .music: return "Music"
        case .people: return "Famous People"
        case .science: return "Science"
        case .holidays: return "Holidays"
        case .government: return "Government"
        case .fun: return "Fun Fact"
        }
    }

    /// SF Symbol used on the badge.
    var symbolName: String {
        switch self {
        case .culture: return "theatermasks.fill"
        case .food: return "fork.knife"
        case .religion: return "sparkles"
        case .population: return "person.3.fill"
        case .landmarks: return "building.columns.fill"
        case .language: return "bubble.left.and.bubble.right.fill"
        case .geography: return "mountain.2.fill"
        case .history: return "hourglass"
        case .animals: return "pawprint.fill"
        case .sports: return "soccerball"
        case .music: return "music.note"
        case .people: return "star.fill"
        case .science: return "atom"
        case .holidays: return "gift.fill"
        case .government: return "building.fill"
        case .fun: return "face.smiling.fill"
        }
    }
}
