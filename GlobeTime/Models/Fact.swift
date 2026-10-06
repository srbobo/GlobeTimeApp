import Foundation

/// One spoken/captioned fact about a place.
struct Fact: Codable, Hashable, Sendable {
    let topic: FactTopic
    let text: String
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
