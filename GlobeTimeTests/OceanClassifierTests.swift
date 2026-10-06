import XCTest
@testable import GlobeTime

final class OceanClassifierTests: XCTestCase {
    func testPolarOceans() {
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.southernOcean), OceanClassifier.southern)
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.arctic), OceanClassifier.arctic)
    }

    func testMajorOceans() {
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.midPacific), OceanClassifier.pacific)
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.midAtlantic), OceanClassifier.atlantic)
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.indianOcean), OceanClassifier.indian)
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: 20, longitude: 160)), OceanClassifier.pacific)
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.gulfOfGuinea), OceanClassifier.atlantic)
    }

    func testSeasMapToTheirOceans() {
        XCTAssertEqual(OceanClassifier.oceanId(for: Spots.caribbean), OceanClassifier.atlantic)
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: 25, longitude: -90)), OceanClassifier.atlantic, "Gulf of Mexico")
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: 35, longitude: 25)), OceanClassifier.atlantic, "Mediterranean")
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: 15, longitude: 88)), OceanClassifier.indian, "Bay of Bengal")
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: 12, longitude: 115)), OceanClassifier.pacific, "South China Sea")
        XCTAssertEqual(OceanClassifier.oceanId(for: GeoCoordinate(latitude: -10, longitude: -85)), OceanClassifier.pacific, "off Peru")
    }

    func testEveryResultIsAKnownOceanId() {
        let known: Set<String> = [OceanClassifier.pacific, OceanClassifier.atlantic, OceanClassifier.indian,
                                  OceanClassifier.arctic, OceanClassifier.southern]
        for latitude in stride(from: -90.0, through: 90.0, by: 15) {
            for longitude in stride(from: -180.0, through: 180.0, by: 15) {
                XCTAssertTrue(known.contains(OceanClassifier.oceanId(for: GeoCoordinate(latitude: latitude, longitude: longitude))))
            }
        }
    }
}
