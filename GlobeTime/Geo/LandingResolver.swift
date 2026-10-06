import Foundation

/// Turns a coordinate into a `Landing`: the hierarchy of places with facts.
struct LandingResolver: Sendable {
    let atlas: WorldAtlas

    /// - Parameter allowWater: when false, a water coordinate is nudged to the nearest coast.
    func resolve(_ coordinate: GeoCoordinate, allowWater: Bool) -> Landing {
        if let country = atlas.country(containing: coordinate) {
            return landLanding(at: coordinate, country: country, nudged: false)
        }
        if !allowWater, let land = atlas.nearestLand(to: coordinate) {
            return landLanding(at: land.coordinate, country: land.country, nudged: true)
        }
        return waterLanding(at: coordinate)
    }

    private func landLanding(at coordinate: GeoCoordinate, country: CountryRegion, nudged: Bool) -> Landing {
        var levels: [CatalogEntry] = []
        if let continent = atlas.catalog[country.continentId] {
            levels.append(continent)
        }
        if country.id != WorldAtlas.antarcticaCountryId, let countryEntry = atlas.catalog[country.id] {
            levels.append(countryEntry)
        }
        var stateId: String?
        if country.id == WorldAtlas.unitedStatesId,
           let state = atlas.state(containing: coordinate),
           let stateEntry = atlas.catalog[state.id] {
            levels.append(stateEntry)
            stateId = state.id
        }
        if let city = atlas.nearestCity(to: coordinate, countryId: country.id, stateId: stateId),
           let cityEntry = atlas.catalog[city.id] {
            levels.append(cityEntry)
        }
        return Landing(coordinate: coordinate, isWater: false, waterBodyName: nil, levels: levels, wasNudgedToLand: nudged)
    }

    private func waterLanding(at coordinate: GeoCoordinate) -> Landing {
        let body = atlas.waterBody(containing: coordinate)
        let oceanId = body?.oceanId ?? OceanClassifier.oceanId(for: coordinate)
        let ocean = atlas.catalog[oceanId]
        let bodyName = body.flatMap { $0.name == ocean?.name ? nil : $0.name }
        return Landing(coordinate: coordinate, isWater: true, waterBodyName: bodyName,
                       levels: ocean.map { [$0] } ?? [], wasNudgedToLand: false)
    }
}
