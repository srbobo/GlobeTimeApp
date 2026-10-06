import XCTest
@testable import GlobeTime

/// Integration tests against the real bundled map data.
final class WorldAtlasTests: XCTestCase {
    private var atlas: WorldAtlas { TestAtlas.shared }

    func testAtlasLoadsExpectedCounts() {
        XCTAssertEqual(atlas.countries.count, 177)
        XCTAssertEqual(atlas.states.count, 51)
        XCTAssertGreaterThan(atlas.waterBodies.count, 20)
        XCTAssertGreaterThan(atlas.cities.count, 250)
        XCTAssertEqual(atlas.catalog.entries(of: .continent).count, 7)
        XCTAssertEqual(atlas.catalog.entries(of: .ocean).count, 6)
    }

    func testCountryLookups() {
        XCTAssertEqual(atlas.country(containing: Spots.paris)?.id, "country-fra")
        XCTAssertEqual(atlas.country(containing: Spots.kansas)?.id, "country-usa")
        XCTAssertEqual(atlas.country(containing: Spots.sydney)?.id, "country-aus")
        XCTAssertEqual(atlas.country(containing: Spots.nairobi)?.id, "country-ken")
        XCTAssertEqual(atlas.country(containing: Spots.antarctica)?.id, "country-ata")
        XCTAssertNil(atlas.country(containing: Spots.midPacific))
        XCTAssertNil(atlas.country(containing: Spots.caspian), "the Caspian Sea is cut out of the land polygons")
    }

    func testStateLookups() {
        XCTAssertEqual(atlas.state(containing: Spots.kansas)?.postal, "KS")
        XCTAssertEqual(atlas.state(containing: GeoCoordinate(latitude: 64, longitude: -150))?.postal, "AK")
        XCTAssertEqual(atlas.state(containing: GeoCoordinate(latitude: 20.8, longitude: -156.3))?.postal, "HI")
        XCTAssertNil(atlas.state(containing: Spots.paris))
    }

    func testWaterLookupsResolveSeasToOceans() {
        XCTAssertEqual(atlas.waterBody(containing: Spots.midPacific)?.oceanId, "ocean-pacific")
        XCTAssertEqual(atlas.waterBody(containing: Spots.caribbean)?.name, "Caribbean Sea")
        XCTAssertEqual(atlas.waterBody(containing: Spots.caribbean)?.oceanId, "ocean-atlantic")
        XCTAssertEqual(atlas.waterBody(containing: Spots.caspian)?.oceanId, "ocean-caspian-sea")
        XCTAssertEqual(atlas.oceanId(for: Spots.indianOcean), "ocean-indian")
        XCTAssertEqual(atlas.oceanId(for: Spots.southernOcean), "ocean-southern")
        XCTAssertEqual(atlas.oceanId(for: Spots.arctic), "ocean-arctic")
    }

    func testEveryOceanIdFromPolygonsExistsInCatalog() {
        for body in atlas.waterBodies {
            XCTAssertNotNil(atlas.catalog[body.oceanId], "\(body.name) maps to unknown ocean \(body.oceanId)")
            XCTAssertEqual(atlas.catalog[body.oceanId]?.level, .ocean)
        }
    }

    func testNearestCityPrefersSameState() {
        let city = atlas.nearestCity(to: Spots.kansas, countryId: "country-usa", stateId: "state-us-ks")
        XCTAssertEqual(city?.id, "city-topeka")
        let anyUS = atlas.nearestCity(to: Spots.kansas, countryId: "country-usa", stateId: nil)
        XCTAssertNotNil(anyUS)
        XCTAssertEqual(atlas.nearestCity(to: Spots.paris, countryId: "country-fra", stateId: nil)?.id, "city-paris")
        XCTAssertNil(atlas.nearestCity(to: Spots.antarctica, countryId: "country-ata", stateId: nil))
    }

    func testNearestLandFromOpenOceanReturnsACoast() throws {
        let result = try XCTUnwrap(atlas.nearestLand(to: Spots.gulfOfGuinea))
        XCTAssertTrue(result.country.continentId == "continent-africa", "Gulf of Guinea is next to West Africa")
        XCTAssertTrue(result.country.shape.contains(result.coordinate), "the nudged point should sit on land")
        XCTAssertLessThan(result.coordinate.distanceKilometers(to: Spots.gulfOfGuinea), 1500)
    }

    func testNearestLandFromCoastalWaterIsVeryClose() throws {
        let offFlorida = GeoCoordinate(latitude: 27.0, longitude: -79.5)
        let result = try XCTUnwrap(atlas.nearestLand(to: offFlorida))
        XCTAssertLessThan(result.coordinate.distanceKilometers(to: offFlorida), 300)
    }

    func testNeighboringCountriesHaveDifferentColors() {
        var vertexOwners: [SIMD2<Double>: Set<String>] = [:]
        var colors: [String: Int] = [:]
        for country in atlas.countries {
            colors[country.id] = country.colorIndex
            for vertex in country.shape.outerVertices {
                vertexOwners[vertex, default: []].insert(country.id)
            }
        }
        var clashes: [String] = []
        for owners in vertexOwners.values where owners.count > 1 {
            let sorted = owners.sorted()
            for a in sorted {
                for b in sorted where a < b && colors[a] == colors[b] {
                    clashes.append("\(a)/\(b)")
                }
            }
        }
        XCTAssertTrue(clashes.isEmpty, "neighbors share a color: \(Set(clashes).sorted())")
        XCTAssertTrue(atlas.countries.allSatisfy { (0..<Palette.land.count).contains($0.colorIndex) })
    }

    func testEveryRegionHasACatalogEntryWithMatchingName() {
        for country in atlas.countries {
            let entry = atlas.catalog[country.id]
            XCTAssertNotNil(entry, country.id)
            XCTAssertEqual(entry?.name, country.name)
            XCTAssertEqual(entry?.level, .country)
            XCTAssertEqual(entry?.parentId, country.continentId)
            XCTAssertNotNil(atlas.catalog[country.continentId], "continent missing for \(country.id)")
        }
        for state in atlas.states {
            XCTAssertEqual(atlas.catalog[state.id]?.name, state.name, state.id)
            XCTAssertEqual(atlas.catalog[state.id]?.parentId, "country-usa")
        }
        for city in atlas.cities {
            let entry = atlas.catalog[city.id]
            XCTAssertEqual(entry?.name, city.name, city.id)
            XCTAssertEqual(entry?.level, .city)
            XCTAssertNotNil(atlas.catalog[city.countryId], "\(city.id) has unknown country")
            if let stateId = city.stateId {
                XCTAssertEqual(atlas.catalog[stateId]?.level, .state, "\(city.id) has unknown state")
                XCTAssertEqual(entry?.parentId, stateId)
            } else {
                XCTAssertEqual(entry?.parentId, city.countryId)
            }
        }
    }

    func testEveryUSStateHasAtLeastOneCity() {
        for state in atlas.states {
            XCTAssertTrue(atlas.cities.contains { $0.stateId == state.id }, "\(state.name) has no city")
        }
    }

    func testCitiesSitInsideTheirCountryOrNearItsCoast() {
        for city in atlas.cities {
            guard let country = atlas.countries.first(where: { $0.id == city.countryId }) else {
                XCTFail("missing country for \(city.id)")
                continue
            }
            if !country.shape.contains(city.coordinate) {
                // Coastal and island capitals can fall outside the coarse 1:110m coastline
                // (Port Vila's island is not drawn at all), but never far from their own country.
                let nearestOwnVertex = country.shape.outerVertices
                    .map { GeoCoordinate(latitude: $0.y, longitude: $0.x).distanceKilometers(to: city.coordinate) }
                    .min() ?? .infinity
                XCTAssertLessThan(nearestOwnVertex, 250, "\(city.name) is \(Int(nearestOwnVertex)) km from \(country.name)")
            }
        }
    }

    func testCatalogAncestryWalksToTheRoot() {
        let chain = atlas.catalog.ancestry(of: "city-topeka").map(\.id)
        XCTAssertEqual(chain, ["city-topeka", "state-us-ks", "country-usa", "continent-north-america"])
        XCTAssertEqual(atlas.catalog.ancestry(of: "nope").count, 0)
    }

    func testCatalogArticles() {
        XCTAssertEqual(atlas.catalog["country-usa"]?.nameWithArticle, "the United States")
        XCTAssertEqual(atlas.catalog["country-usa"]?.capitalizedNameWithArticle, "The United States")
        XCTAssertEqual(atlas.catalog["country-fra"]?.nameWithArticle, "France")
        XCTAssertEqual(atlas.catalog["ocean-pacific"]?.nameWithArticle, "the Pacific Ocean")
    }

    func testMissingResourceThrows() {
        XCTAssertThrowsError(try WorldAtlas.load(from: Bundle(for: WorldAtlasTests.self))) { error in
            XCTAssertEqual(error as? WorldAtlas.LoadError, .missingResource("countries.geojson"))
        }
    }

    func testLookupPerformance() {
        let points = (0..<200).map { index in
            GeoCoordinate(latitude: Double(index % 170) - 85, longitude: Double((index * 37) % 360) - 180)
        }
        measure {
            for point in points {
                _ = atlas.country(containing: point)
            }
        }
    }
}
