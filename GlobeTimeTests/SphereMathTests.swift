import XCTest
@testable import GlobeTime

final class SphereMathTests: XCTestCase {
    func testPrimeMeridianEquatorFacesPositiveZ() {
        let vector = SphereMath.unitVector(latitude: 0, longitude: 0)
        XCTAssertEqual(vector.x, 0, accuracy: 1e-9)
        XCTAssertEqual(vector.y, 0, accuracy: 1e-9)
        XCTAssertEqual(vector.z, 1, accuracy: 1e-9)
    }

    func testEastIsPositiveXAndNorthIsPositiveY() {
        let east = SphereMath.unitVector(latitude: 0, longitude: 90)
        XCTAssertEqual(east.x, 1, accuracy: 1e-9)
        let north = SphereMath.unitVector(latitude: 90, longitude: 0)
        XCTAssertEqual(north.y, 1, accuracy: 1e-9)
    }

    func testRoundTripThroughUnitVector() {
        for latitude in stride(from: -80.0, through: 80.0, by: 20) {
            for longitude in stride(from: -170.0, through: 170.0, by: 35) {
                let vector = SphereMath.unitVector(latitude: latitude, longitude: longitude)
                let back = SphereMath.coordinate(fromUnitVector: vector)
                XCTAssertEqual(back.latitude, latitude, accuracy: 1e-6)
                XCTAssertEqual(back.longitude, longitude, accuracy: 1e-6)
            }
        }
    }

    func testCoordinateFromScaledVector() {
        let vector = SphereMath.unitVector(latitude: 30, longitude: 45) * 4
        let back = SphereMath.coordinate(fromUnitVector: vector)
        XCTAssertEqual(back.latitude, 30, accuracy: 1e-6)
        XCTAssertEqual(back.longitude, 45, accuracy: 1e-6)
    }

    func testZeroVectorDoesNotCrash() {
        let back = SphereMath.coordinate(fromUnitVector: .zero)
        XCTAssertEqual(back.latitude, 0)
        XCTAssertEqual(back.longitude, 0)
    }

    func testTextureCoordinatesAreEquirectangularWithNorthAtTop() {
        let topLeft = SphereMath.textureCoordinate(latitude: 90, longitude: -180)
        XCTAssertEqual(topLeft.x, 0, accuracy: 1e-9)
        XCTAssertEqual(topLeft.y, 0, accuracy: 1e-9)
        let center = SphereMath.textureCoordinate(latitude: 0, longitude: 0)
        XCTAssertEqual(center.x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(center.y, 0.5, accuracy: 1e-9)
        let bottomRight = SphereMath.textureCoordinate(latitude: -90, longitude: 180)
        XCTAssertEqual(bottomRight.x, 1, accuracy: 1e-9)
        XCTAssertEqual(bottomRight.y, 1, accuracy: 1e-9)
    }

    func testPixelMapping() {
        let pixel = SphereMath.pixel(latitude: 0, longitude: 0, width: 2048, height: 1024)
        XCTAssertEqual(pixel.x, 1024, accuracy: 1e-9)
        XCTAssertEqual(pixel.y, 512, accuracy: 1e-9)
    }

    func testSpinAngleBringsLongitudeToFront() {
        // Rotating the globe by spinAngle about +Y must move the point at `longitude` onto +Z.
        for longitude in [-120.0, -30.0, 0.0, 45.0, 170.0] {
            let angle = SphereMath.spinAngle(facingLongitude: longitude)
            let point = SphereMath.unitVector(latitude: 0, longitude: longitude)
            let rotatedX = point.x * cos(angle) + point.z * sin(angle)
            let rotatedZ = -point.x * sin(angle) + point.z * cos(angle)
            XCTAssertEqual(rotatedX, 0, accuracy: 1e-9, "longitude \(longitude)")
            XCTAssertEqual(rotatedZ, 1, accuracy: 1e-9, "longitude \(longitude)")
        }
    }

    func testTiltAngleIsClamped() {
        let max = 1.0
        XCTAssertEqual(SphereMath.tiltAngle(facingLatitude: 30, maxTilt: max), 30 * .pi / 180, accuracy: 1e-9)
        XCTAssertEqual(SphereMath.tiltAngle(facingLatitude: 89, maxTilt: max), max)
        XCTAssertEqual(SphereMath.tiltAngle(facingLatitude: -89, maxTilt: max), -max)
    }

    func testRaySphereIntersectionHitsTheNearSide() throws {
        let hit = try XCTUnwrap(SphereMath.raySphereIntersection(origin: SIMD3(0, 0, 5), direction: SIMD3(0, 0, -1), radius: 1))
        XCTAssertEqual(hit.z, 1, accuracy: 1e-9)
        XCTAssertEqual(hit.x, 0, accuracy: 1e-9)
        // Direction length must not matter.
        let scaled = try XCTUnwrap(SphereMath.raySphereIntersection(origin: SIMD3(0, 0, 5), direction: SIMD3(0, 0, -10), radius: 1))
        XCTAssertEqual(scaled.z, 1, accuracy: 1e-9)
    }

    func testRaySphereIntersectionOnTheEquatorPlaneAndGrazing() throws {
        // Exactly in the equatorial plane (the case that tripped mesh hit testing).
        let equator = try XCTUnwrap(SphereMath.raySphereIntersection(origin: SIMD3(0.3, 0, 5), direction: SIMD3(0, 0, -1), radius: 1))
        XCTAssertEqual(equator.y, 0, accuracy: 1e-12)
        XCTAssertEqual(equator.x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(equator.z, (1 - 0.09).squareRoot(), accuracy: 1e-9)
        // Tangent ray touches the sphere once.
        XCTAssertNotNil(SphereMath.raySphereIntersection(origin: SIMD3(1, 0, 5), direction: SIMD3(0, 0, -1), radius: 1))
    }

    func testRaySphereIntersectionMisses() {
        XCTAssertNil(SphereMath.raySphereIntersection(origin: SIMD3(1.5, 0, 5), direction: SIMD3(0, 0, -1), radius: 1))
        XCTAssertNil(SphereMath.raySphereIntersection(origin: SIMD3(0, 0, 5), direction: SIMD3(0, 0, 1), radius: 1), "pointing away")
        XCTAssertNil(SphereMath.raySphereIntersection(origin: SIMD3(0, 0, 5), direction: .zero, radius: 1))
        XCTAssertNil(SphereMath.raySphereIntersection(origin: SIMD3(0, 0, 5), direction: SIMD3(0, 0, -1), radius: 0))
    }

    func testRayStartingInsideTheSphereExitsThroughTheFarSide() throws {
        let hit = try XCTUnwrap(SphereMath.raySphereIntersection(origin: .zero, direction: SIMD3(0, 1, 0), radius: 2))
        XCTAssertEqual(hit.y, 2, accuracy: 1e-9)
    }

    func testShortestRotationTakesTheShortWayAround() {
        XCTAssertEqual(SphereMath.shortestRotation(from: 0.1, to: 2 * .pi - 0.1), -0.2, accuracy: 1e-9)
        XCTAssertEqual(SphereMath.shortestRotation(from: 2 * .pi - 0.1, to: 0.1), 0.2, accuracy: 1e-9)
        XCTAssertEqual(SphereMath.shortestRotation(from: 1, to: 2), 1, accuracy: 1e-9)
        XCTAssertEqual(abs(SphereMath.shortestRotation(from: 0, to: .pi)), .pi, accuracy: 1e-9)
    }
}
