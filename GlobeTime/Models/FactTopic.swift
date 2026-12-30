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
        case .culture: return String(localized: "Culture", comment: "Fact topic badge")
        case .food: return String(localized: "Food & Drink", comment: "Fact topic badge")
        case .religion: return String(localized: "Religion", comment: "Fact topic badge")
        case .population: return String(localized: "People & Population", comment: "Fact topic badge")
        case .landmarks: return String(localized: "Landmarks", comment: "Fact topic badge")
        case .language: return String(localized: "Language", comment: "Fact topic badge and the Settings language section")
        case .geography: return String(localized: "Geography", comment: "Fact topic badge")
        case .history: return String(localized: "History", comment: "Fact topic badge")
        case .animals: return String(localized: "Animals", comment: "Fact topic badge")
        case .sports: return String(localized: "Sports", comment: "Fact topic badge")
        case .music: return String(localized: "Music", comment: "Fact topic badge")
        case .people: return String(localized: "Famous People", comment: "Fact topic badge")
        case .science: return String(localized: "Science", comment: "Fact topic badge")
        case .holidays: return String(localized: "Holidays", comment: "Fact topic badge")
        case .government: return String(localized: "Government", comment: "Fact topic badge")
        case .fun: return String(localized: "Fun Fact", comment: "Fact topic badge")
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
