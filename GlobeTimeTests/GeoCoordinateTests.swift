import XCTest
@testable import GlobeTime

final class GeoCoordinateTests: XCTestCase {
    func testLongitudeIsNormalizedIntoRange() {
        XCTAssertEqual(GeoCoordinate(latitude: 0, longitude: 190).longitude, -170, accuracy: 1e-9)
        XCTAssertEqual(GeoCoordinate(latitude: 0, longitude: -190).longitude, 170, accuracy: 1e-9)
        XCTAssertEqual(GeoCoordinate(latitude: 0, longitude: 180).longitude, -180, accuracy: 1e-9)
        XCTAssertEqual(GeoCoordinate(latitude: 0, longitude: 540).longitude, -180, accuracy: 1e-9)
        XCTAssertEqual(GeoCoordinate(latitude: 0, longitude: 45).longitude, 45, accuracy: 1e-9)
    }

    func testLatitudeIsClamped() {
        XCTAssertEqual(GeoCoordinate(latitude: 95, longitude: 0).latitude, 90)
        XCTAssertEqual(GeoCoordinate(latitude: -100, longitude: 0).latitude, -90)
    }

    func testNonFiniteLongitudeBecomesZero() {
        XCTAssertEqual(GeoCoordinate.normalizedLongitude(.nan), 0)
        XCTAssertEqual(GeoCoordinate.normalizedLongitude(.infinity), 0)
    }

    func testHaversineDistanceParisToLondon() {
        let london = GeoCoordinate(latitude: 51.5074, longitude: -0.1278)
        let paris = GeoCoordinate(latitude: 48.8566, longitude: 2.3522)
        XCTAssertEqual(london.distanceKilometers(to: paris), 343.5, accuracy: 3)
        XCTAssertEqual(paris.distanceKilometers(to: paris), 0, accuracy: 1e-9)
    }

    func testDistanceIsSymmetric() {
        XCTAssertEqual(Spots.sydney.distanceKilometers(to: Spots.paris), Spots.paris.distanceKilometers(to: Spots.sydney), accuracy: 1e-6)
    }
}
