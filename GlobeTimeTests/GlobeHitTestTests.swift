import SceneKit
import XCTest
@testable import GlobeTime

/// Hit testing through a real SCNView for several globe orientations.
@MainActor
final class GlobeHitTestTests: XCTestCase {
    private func makeView(center: GeoCoordinate) -> (GlobeController, SCNView) {
        let controller = GlobeController(scene: GlobeScene(texture: nil), initialCenter: center)
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        view.scene = controller.scene.scene
        controller.attach(to: view)
        controller.viewDidLayout(size: view.bounds.size)
        return (controller, view)
    }

    func testCenterTapHitsTheCenterCoordinateForManyOrientations() {
        let centers = [
            GeoCoordinate(latitude: 35, longitude: -95),
            GeoCoordinate(latitude: 0, longitude: -150),
            GeoCoordinate(latitude: 0, longitude: 0),
            GeoCoordinate(latitude: -33, longitude: 151),
            GeoCoordinate(latitude: 60, longitude: 10),
            GeoCoordinate(latitude: 0, longitude: 180),
        ]
        for center in centers {
            let (controller, view) = makeView(center: center)
            defer { controller.detach() }
            let hit = controller.scene.coordinate(at: CGPoint(x: 200, y: 200), in: view)
            XCTAssertNotNil(hit, "no hit at the center for \(center)")
            guard let hit else { continue }
            XCTAssertEqual(hit.latitude, center.latitude, accuracy: 1.5, "\(center)")
            let lonDelta = abs(GeoCoordinate.normalizedLongitude(hit.longitude - center.longitude))
            XCTAssertLessThan(lonDelta, 1.5, "\(center) hit \(hit)")
        }
    }

    func testOffCenterTapsLandEastAndNorthOfCenter() throws {
        let (controller, view) = makeView(center: GeoCoordinate(latitude: 0, longitude: 0))
        defer { controller.detach() }
        let east = try XCTUnwrap(controller.scene.coordinate(at: CGPoint(x: 260, y: 200), in: view))
        XCTAssertGreaterThan(east.longitude, 5)
        XCTAssertEqual(east.latitude, 0, accuracy: 1.5)
        let north = try XCTUnwrap(controller.scene.coordinate(at: CGPoint(x: 200, y: 140), in: view))
        XCTAssertGreaterThan(north.latitude, 5)
    }
}
