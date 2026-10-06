import XCTest
@testable import GlobeTime

final class LandingResolverTests: XCTestCase {
    private var resolver: LandingResolver { TestAtlas.resolver }

    func testLandLandingInTheUnitedStatesHasFourLevels() {
        let landing = resolver.resolve(Spots.kansas, allowWater: true)
        XCTAssertFalse(landing.isWater)
        XCTAssertFalse(landing.wasNudgedToLand)
        XCTAssertEqual(landing.levels.map(\.level), [.continent, .country, .state, .city])
        XCTAssertEqual(landing.levels.map(\.id), ["continent-north-america", "country-usa", "state-us-ks", "city-topeka"])
        XCTAssertEqual(landing.primaryEntry?.id, "country-usa")
        XCTAssertEqual(landing.headlineEntry?.id, "city-topeka")
        XCTAssertEqual(landing.entry(for: .state)?.name, "Kansas")
        XCTAssertEqual(landing.coordinate, Spots.kansas)
    }

    func testLandLandingOutsideTheUSHasNoStateLevel() {
        let landing = resolver.resolve(Spots.paris, allowWater: true)
        XCTAssertEqual(landing.levels.map(\.level), [.continent, .country, .city])
        XCTAssertEqual(landing.levels.map(\.id), ["continent-europe", "country-fra", "city-paris"])
    }

    func testAntarcticaShowsOnlyTheContinent() {
        let landing = resolver.resolve(Spots.antarctica, allowWater: true)
        XCTAssertEqual(landing.levels.map(\.id), ["continent-antarctica"])
        XCTAssertEqual(landing.primaryEntry?.name, "Antarctica")
    }

    func testWaterLandingWhenAllowed() {
        let landing = resolver.resolve(Spots.midPacific, allowWater: true)
        XCTAssertTrue(landing.isWater)
        XCTAssertEqual(landing.levels.map(\.id), ["ocean-pacific"])
        XCTAssertNil(landing.waterBodyName, "open ocean has no separate sea name")
    }

    func testSeaNameIsReportedForWaterLanding() {
        let landing = resolver.resolve(Spots.caribbean, allowWater: true)
        XCTAssertTrue(landing.isWater)
        XCTAssertEqual(landing.waterBodyName, "Caribbean Sea")
        XCTAssertEqual(landing.headlineEntry?.id, "ocean-atlantic")
    }

    func testCaspianSeaIsItsOwnWaterEntry() {
        let landing = resolver.resolve(Spots.caspian, allowWater: true)
        XCTAssertTrue(landing.isWater)
        XCTAssertEqual(landing.levels.map(\.id), ["ocean-caspian-sea"])
        XCTAssertNil(landing.waterBodyName)
    }

    func testWaterLandingIsNudgedToLandWhenNotAllowed() {
        let landing = resolver.resolve(Spots.gulfOfGuinea, allowWater: false)
        XCTAssertFalse(landing.isWater)
        XCTAssertTrue(landing.wasNudgedToLand)
        XCTAssertEqual(landing.levels.first?.id, "continent-africa")
        XCTAssertNotEqual(landing.coordinate, Spots.gulfOfGuinea)
        XCTAssertNotNil(landing.entry(for: .country))
        XCTAssertNotNil(landing.entry(for: .city))
    }

    func testLandLandingIsNeverNudged() {
        let landing = resolver.resolve(Spots.sydney, allowWater: false)
        XCTAssertFalse(landing.wasNudgedToLand)
        XCTAssertEqual(landing.entry(for: .country)?.id, "country-aus")
    }

    func testEveryLevelIdHasACatalogEntry() {
        for spot in [Spots.kansas, Spots.paris, Spots.sydney, Spots.nairobi, Spots.midPacific, Spots.caribbean] {
            let landing = resolver.resolve(spot, allowWater: true)
            XCTAssertFalse(landing.levels.isEmpty, "\(spot)")
            for entry in landing.levels {
                XCTAssertNotNil(TestAtlas.shared.catalog[entry.id])
            }
            XCTAssertEqual(landing.levels.map(\.level.sortOrder), landing.levels.map(\.level.sortOrder).sorted())
        }
    }

    func testGridOfPointsAlwaysResolvesToSomething() {
        for latitude in stride(from: -85.0, through: 85.0, by: 17) {
            for longitude in stride(from: -180.0, through: 170.0, by: 23) {
                let point = GeoCoordinate(latitude: latitude, longitude: longitude)
                let landing = resolver.resolve(point, allowWater: true)
                XCTAssertFalse(landing.levels.isEmpty, "no levels at \(point)")
                let dry = resolver.resolve(point, allowWater: false)
                XCTAssertFalse(dry.isWater, "still water at \(point)")
            }
        }
    }
}
