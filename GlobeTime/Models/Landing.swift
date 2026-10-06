import Foundation

/// Where the pin ended up and which fact levels are available there.
struct Landing: Hashable, Sendable {
    /// The coordinate the pin is drawn at (after any nudge to land).
    let coordinate: GeoCoordinate
    /// True when the pin is in an ocean (or the Caspian Sea).
    let isWater: Bool
    /// The specific sea, bay or gulf name when it differs from the ocean name (e.g. "Caribbean Sea").
    let waterBodyName: String?
    /// Levels from broadest to narrowest, e.g. [continent, country, state, city] or [ocean].
    let levels: [CatalogEntry]
    /// True when a water landing was moved to the nearest coast because the previous landing was water too.
    let wasNudgedToLand: Bool

    /// The most specific place, used for the headline ("You landed in Kansas!").
    var headlineEntry: CatalogEntry? {
        levels.last
    }

    /// The broad place, used for the headline when a country is available ("You landed in the United States!").
    var primaryEntry: CatalogEntry? {
        levels.first { $0.level == .country } ?? levels.first
    }

    func entry(for level: GeoLevel) -> CatalogEntry? {
        levels.first { $0.level == level }
    }
}
