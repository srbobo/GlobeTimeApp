import Foundation

/// The two explorer avatars a child can pick from. No other customization.
enum AvatarKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case boy
    case girl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boy: return String(localized: "Boy Explorer", comment: "Avatar name")
        case .girl: return String(localized: "Girl Explorer", comment: "Avatar name")
        }
    }
}

/// One child who plays Globe Time.
struct ExplorerProfile: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var avatar: AvatarKind
    let createdAt: Date
    /// How hard the facts read for this child; they can step it easier or harder on the fact card.
    var readingLevel: ReadingLevel

    static let maxNameLength = 20
    /// Explorers saved before reading levels existed heard the original text, so they keep it.
    static let defaultReadingLevel = ReadingLevel.storyteller

    init(id: UUID, name: String, avatar: AvatarKind, createdAt: Date, readingLevel: ReadingLevel = defaultReadingLevel) {
        self.id = id
        self.name = name
        self.avatar = avatar
        self.createdAt = createdAt
        self.readingLevel = readingLevel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        avatar = try container.decode(AvatarKind.self, forKey: .avatar)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        readingLevel = try container.decodeIfPresent(ReadingLevel.self, forKey: .readingLevel) ?? Self.defaultReadingLevel
    }

    /// Trims, collapses inner whitespace, and caps the length. Returns nil when nothing is left.
    static func cleanedName(_ raw: String) -> String? {
        let words = raw.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let joined = words.joined(separator: " ")
        let capped = String(joined.prefix(maxNameLength)).trimmingCharacters(in: .whitespaces)
        return capped.isEmpty ? nil : capped
    }
}

/// Points at one fact: the place it belongs to and its index in that place's fact list.
struct FactRef: Hashable, Comparable, Sendable, CustomStringConvertible {
    let placeId: String
    let index: Int

    /// Storage key, e.g. "country-fra#7".
    var key: String { "\(placeId)#\(index)" }

    init(placeId: String, index: Int) {
        self.placeId = placeId
        self.index = index
    }

    init?(key: String) {
        guard let hash = key.lastIndex(of: "#"), let index = Int(key[key.index(after: hash)...]), index >= 0 else {
            return nil
        }
        let placeId = String(key[..<hash])
        guard !placeId.isEmpty else { return nil }
        self.init(placeId: placeId, index: index)
    }

    var description: String { key }

    static func < (lhs: FactRef, rhs: FactRef) -> Bool {
        (lhs.placeId, lhs.index) < (rhs.placeId, rhs.index)
    }
}
