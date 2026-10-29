import Foundation

/// One spoken/captioned fact about a place.
struct Fact: Codable, Hashable, Sendable {
    let topic: FactTopic
    /// The original read-aloud text, which is also the Storyteller reading level.
    let text: String
    /// Easier retellings for kids reading on their own (nil until a place's facts are leveled).
    let levels: LeveledText?

    init(topic: FactTopic, text: String, levels: LeveledText? = nil) {
        self.topic = topic
        self.text = text
        self.levels = levels
    }

    /// The fact's text at `level`, falling back to the original when no easier version exists.
    func text(at level: ReadingLevel) -> String {
        switch level {
        case .starter: return levels?.starter ?? text
        case .early: return levels?.early ?? text
        case .growing: return levels?.growing ?? text
        case .storyteller: return text
        }
    }
}

/// The three easier versions of a fact (see docs/READING_LEVELS_GUIDE.md).
struct LeveledText: Codable, Hashable, Sendable {
    let starter: String
    let early: String
    let growing: String
}

/// A place together with its 25 facts, decoded from `Resources/Facts/<id>.json`.
struct Place: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let level: GeoLevel
    let parentId: String?
    let facts: [Fact]

    /// The number of facts every place is expected to ship with.
    static let expectedFactCount = 25
}
