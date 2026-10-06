import XCTest
@testable import GlobeTime

final class GeoShapeTests: XCTestCase {
    private let square = GeoRing(points: [SIMD2(0, 0), SIMD2(10, 0), SIMD2(10, 10), SIMD2(0, 10), SIMD2(0, 0)])

    func testRingContainsInteriorPoint() {
        XCTAssertTrue(square.contains(SIMD2(5, 5)))
        XCTAssertTrue(square.contains(SIMD2(0.5, 9.5)))
    }

    func testRingRejectsExteriorPoint() {
        XCTAssertFalse(square.contains(SIMD2(11, 5)))
        XCTAssertFalse(square.contains(SIMD2(5, -1)))
        XCTAssertFalse(square.contains(SIMD2(-50, 50)))
    }

    func testRingWithFewerThanThreePointsContainsNothing() {
        let line = GeoRing(points: [SIMD2(0, 0), SIMD2(1, 1)])
        XCTAssertFalse(line.contains(SIMD2(0.5, 0.5)))
    }

    func testHoleExcludesPoint() {
        let hole = GeoRing(points: [SIMD2(4, 4), SIMD2(6, 4), SIMD2(6, 6), SIMD2(4, 6), SIMD2(4, 4)])
        let polygon = GeoPolygon(outer: square, holes: [hole])
        XCTAssertTrue(polygon.contains(SIMD2(2, 2)))
        XCTAssertFalse(polygon.contains(SIMD2(5, 5)))
    }

    func testMultiPolygonShapeAndBoundingBox() {
        let far = GeoRing(points: [SIMD2(100, 40), SIMD2(110, 40), SIMD2(110, 50), SIMD2(100, 50), SIMD2(100, 40)])
        let shape = GeoShape(polygons: [GeoPolygon(outer: square, holes: []), GeoPolygon(outer: far, holes: [])])
        XCTAssertEqual(shape.boundingBox.minX, 0)
        XCTAssertEqual(shape.boundingBox.maxX, 110)
        XCTAssertEqual(shape.boundingBox.maxY, 50)
        XCTAssertTrue(shape.contains(GeoCoordinate(latitude: 5, longitude: 5)))
        XCTAssertTrue(shape.contains(GeoCoordinate(latitude: 45, longitude: 105)))
        XCTAssertFalse(shape.contains(GeoCoordinate(latitude: 25, longitude: 50)))
        XCTAssertEqual(shape.outerVertices.count, 10)
    }

    func testConcavePolygon() {
        // A "C" shape: the notch on the right must be outside.
        let c = GeoRing(points: [SIMD2(0, 0), SIMD2(10, 0), SIMD2(10, 3), SIMD2(3, 3), SIMD2(3, 7), SIMD2(10, 7),
                                 SIMD2(10, 10), SIMD2(0, 10), SIMD2(0, 0)])
        XCTAssertTrue(c.contains(SIMD2(1, 5)))
        XCTAssertFalse(c.contains(SIMD2(8, 5)))
        XCTAssertTrue(c.contains(SIMD2(8, 1)))
    }

    func testCentroidIsAverageOfVertices() {
        let centroid = square.centroid
        XCTAssertEqual(centroid.x, 4, accuracy: 1e-9) // (0+10+10+0+0)/5
        XCTAssertEqual(centroid.y, 4, accuracy: 1e-9)
    }

    func testGeoJSONDecodingPolygonAndMultiPolygon() throws {
        let json = """
        {"type":"FeatureCollection","features":[
          {"type":"Feature","properties":{"name":"A","oceanId":"ocean-x"},
           "geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[0,10],[0,0]]]}},
          {"type":"Feature","properties":{"name":"B","oceanId":"ocean-y"},
           "geometry":{"type":"MultiPolygon","coordinates":[[[[20,20],[30,20],[30,30],[20,30],[20,20]]],
                                                            [[[40,40],[50,40],[50,50],[40,50],[40,40]]]]}}
        ]}
        """
        let collection = try JSONDecoder().decode(GeoJSONFeatureCollection<MarineProperties>.self, from: Data(json.utf8))
        XCTAssertEqual(collection.features.count, 2)
        XCTAssertEqual(collection.features[0].geometry.shape.polygons.count, 1)
        XCTAssertEqual(collection.features[1].geometry.shape.polygons.count, 2)
        XCTAssertTrue(collection.features[1].geometry.shape.contains(GeoCoordinate(latitude: 45, longitude: 45)))
    }

    func testGeoJSONRejectsUnsupportedGeometry() {
        let json = """
        {"type":"FeatureCollection","features":[{"type":"Feature","properties":{"name":"P","oceanId":"o"},
         "geometry":{"type":"Point","coordinates":[1,2]}}]}
        """
        XCTAssertThrowsError(try JSONDecoder().decode(GeoJSONFeatureCollection<MarineProperties>.self, from: Data(json.utf8)))
    }
}
