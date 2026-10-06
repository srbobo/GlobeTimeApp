import Foundation

struct CountryRegion: Hashable, Sendable {
    let id: String
    let name: String
    let continentId: String
    let colorIndex: Int
    let shape: GeoShape
}

struct StateRegion: Hashable, Sendable {
    let id: String
    let name: String
    let postal: String
    let countryId: String
    let shape: GeoShape
}

struct WaterRegion: Hashable, Sendable {
    let name: String
    let oceanId: String
    let shape: GeoShape
}

/// All geographic data the game needs, loaded once from the bundle.
struct WorldAtlas: Sendable {
    let countries: [CountryRegion]
    let states: [StateRegion]
    let waterBodies: [WaterRegion]
    let cities: [City]
    let catalog: PlaceCatalog

    /// Antarctica exists as both a continent and a "country" polygon; only the continent level is shown.
    static let antarcticaCountryId = "country-ata"
    static let unitedStatesId = "country-usa"

    enum LoadError: Error, Equatable {
        case missingResource(String)
    }

    static func load(from bundle: Bundle) throws -> WorldAtlas {
        func data(_ name: String, _ ext: String) throws -> Data {
            guard let url = bundle.url(forResource: name, withExtension: ext) else {
                throw LoadError.missingResource("\(name).\(ext)")
            }
            return try Data(contentsOf: url)
        }
        return try WorldAtlas(
            countriesData: data("countries", "geojson"),
            statesData: data("us_states", "geojson"),
            marineData: data("marine", "geojson"),
            citiesData: data("cities", "json"),
            catalogData: data("catalog", "json"))
    }

    init(countriesData: Data, statesData: Data, marineData: Data, citiesData: Data, catalogData: Data) throws {
        let decoder = JSONDecoder()
        let countryFeatures = try decoder.decode(GeoJSONFeatureCollection<CountryProperties>.self, from: countriesData)
        let stateFeatures = try decoder.decode(GeoJSONFeatureCollection<StateProperties>.self, from: statesData)
        let marineFeatures = try decoder.decode(GeoJSONFeatureCollection<MarineProperties>.self, from: marineData)
        countries = countryFeatures.features.map {
            CountryRegion(id: $0.properties.id, name: $0.properties.name, continentId: $0.properties.continentId,
                          colorIndex: $0.properties.colorIndex, shape: $0.geometry.shape)
        }
        states = stateFeatures.features.map {
            StateRegion(id: $0.properties.id, name: $0.properties.name, postal: $0.properties.postal,
                        countryId: $0.properties.countryId, shape: $0.geometry.shape)
        }
        waterBodies = marineFeatures.features.map {
            WaterRegion(name: $0.properties.name, oceanId: $0.properties.oceanId, shape: $0.geometry.shape)
        }
        cities = try City.loadAll(from: citiesData)
        catalog = try PlaceCatalog.load(from: catalogData)
    }

    init(countries: [CountryRegion], states: [StateRegion], waterBodies: [WaterRegion], cities: [City], catalog: PlaceCatalog) {
        self.countries = countries
        self.states = states
        self.waterBodies = waterBodies
        self.cities = cities
        self.catalog = catalog
    }

    // MARK: - Lookups

    func country(containing coordinate: GeoCoordinate) -> CountryRegion? {
        countries.first { $0.shape.contains(coordinate) }
    }

    func state(containing coordinate: GeoCoordinate) -> StateRegion? {
        states.first { $0.shape.contains(coordinate) }
    }

    func waterBody(containing coordinate: GeoCoordinate) -> WaterRegion? {
        waterBodies.first { $0.shape.contains(coordinate) }
    }

    /// The ocean id for a water coordinate, falling back to rule-based classification.
    func oceanId(for coordinate: GeoCoordinate) -> String {
        waterBody(containing: coordinate)?.oceanId ?? OceanClassifier.oceanId(for: coordinate)
    }

    /// Nearest city with a fact file. Prefers cities inside `stateId`, then inside `countryId`.
    func nearestCity(to coordinate: GeoCoordinate, countryId: String, stateId: String?) -> City? {
        let inState = stateId.map { state in cities.filter { $0.stateId == state } } ?? []
        let candidates = inState.isEmpty ? cities.filter { $0.countryId == countryId } : inState
        return candidates.min { lhs, rhs in
            lhs.coordinate.distanceKilometers(to: coordinate) < rhs.coordinate.distanceKilometers(to: coordinate)
        }
    }

    /// The closest coastline vertex of any country, with the country that owns it.
    /// The returned coordinate is nudged slightly inland so the pin sits on dry land.
    func nearestLand(to coordinate: GeoCoordinate) -> (coordinate: GeoCoordinate, country: CountryRegion)? {
        let target = SphereMath.unitVector(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var best: (dot: Double, point: SIMD2<Double>, ring: GeoRing, country: CountryRegion)?
        for country in countries {
            for polygon in country.shape.polygons {
                for point in polygon.outer.points {
                    let candidate = SphereMath.unitVector(latitude: point.y, longitude: point.x)
                    let dot = SphereMath.dot(target, candidate)
                    if let current = best, dot <= current.dot { continue }
                    best = (dot, point, polygon.outer, country)
                }
            }
        }
        guard let found = best else { return nil }
        let inland = GeoCoordinate(latitude: found.point.y, longitude: found.point.x)
        for fraction in [0.03, 0.08, 0.15] {
            let centroid = found.ring.centroid
            let candidate = GeoCoordinate(
                latitude: found.point.y + (centroid.y - found.point.y) * fraction,
                longitude: found.point.x + (centroid.x - found.point.x) * fraction)
            if found.country.shape.contains(candidate) {
                return (candidate, found.country)
            }
        }
        return (inland, found.country)
    }
}
