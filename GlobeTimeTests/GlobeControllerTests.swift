import SceneKit
import XCTest
@testable import GlobeTime

@MainActor
final class GlobeControllerTests: XCTestCase {
    private var controller: GlobeController!
    private var landings: [GeoCoordinate] = []
    private var interactions = 0
    private var rests = 0

    override func setUp() async throws {
        let scene = GlobeScene(texture: nil)
        controller = GlobeController(scene: scene, initialCenter: GeoCoordinate(latitude: 35, longitude: -95),
                                     generator: SeededRandomNumberGenerator(seed: 1))
        // Pretend every touch hits the globe at the coordinate under the screen center.
        controller.coordinateResolver = { [unowned self] point in
            point.x < 0 ? nil : self.controller.centerCoordinate
        }
        controller.radiusResolver = { 200 }
        landings = []
        interactions = 0
        rests = 0
        controller.onLanding = { [unowned self] in self.landings.append($0) }
        controller.onInteractionStarted = { [unowned self] in self.interactions += 1 }
        controller.onRest = { [unowned self] in self.rests += 1 }
    }

    func testInitialOrientationCentersTheRequestedCoordinate() {
        XCTAssertEqual(controller.centerCoordinate.latitude, 35, accuracy: 1e-6)
        XCTAssertEqual(controller.centerCoordinate.longitude, -95, accuracy: 1e-6)
        XCTAssertFalse(controller.isSpinning)
    }

    func testSpinRandomlyStartsSpinningAndNotifies() {
        controller.spinRandomly()
        XCTAssertTrue(controller.isSpinning)
        XCTAssertEqual(interactions, 1)
        XCTAssertGreaterThanOrEqual(abs(controller.spin.angularVelocity), 6)
    }

    func testTouchWhileSpinningStopsAndLands() {
        controller.setAngularVelocity(8)
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        XCTAssertFalse(controller.isSpinning)
        XCTAssertEqual(controller.spin.angularVelocity, 0)
        XCTAssertEqual(landings.count, 1)
        controller.touchEnded(at: CGPoint(x: 100, y: 100), time: 0.1)
        XCTAssertEqual(landings.count, 1, "the release of the stopping touch is not a tap")
    }

    func testTouchOffTheGlobeWhileSpinningJustStops() {
        controller.setAngularVelocity(8)
        controller.touchBegan(at: CGPoint(x: -1, y: 0), time: 0)
        XCTAssertFalse(controller.isSpinning)
        XCTAssertTrue(landings.isEmpty)
        XCTAssertEqual(rests, 1)
    }

    func testTapOnStillGlobeLands() {
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        controller.touchMoved(to: CGPoint(x: 103, y: 101), time: 0.05)
        controller.touchEnded(at: CGPoint(x: 103, y: 101), time: 0.1)
        XCTAssertEqual(landings.count, 1)
        XCTAssertEqual(interactions, 0, "a tap is not a drag")
    }

    func testLongPressIsNotATap() {
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        controller.touchEnded(at: CGPoint(x: 100, y: 100), time: 2)
        XCTAssertTrue(landings.isEmpty)
    }

    func testDragRotatesAndFlickSpins() {
        let startAngle = controller.spin.angle
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        for step in 1...6 {
            controller.touchMoved(to: CGPoint(x: 100 + 40 * step, y: 100), time: Double(step) * 0.016)
        }
        XCTAssertTrue(controller.isDragging)
        XCTAssertEqual(interactions, 1)
        XCTAssertNotEqual(controller.spin.angle, startAngle)
        controller.touchEnded(at: CGPoint(x: 340, y: 100), time: 0.1)
        XCTAssertFalse(controller.isDragging)
        XCTAssertTrue(controller.isSpinning, "a fast release keeps spinning")
        XCTAssertGreaterThan(controller.spin.angularVelocity, 0)
        XCTAssertTrue(landings.isEmpty)
    }

    func testSlowDragComesToRest() {
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        controller.touchMoved(to: CGPoint(x: 130, y: 100), time: 1)
        controller.touchMoved(to: CGPoint(x: 131, y: 100), time: 2)
        controller.touchEnded(at: CGPoint(x: 131, y: 100), time: 3)
        XCTAssertFalse(controller.isSpinning)
        XCTAssertEqual(rests, 1)
    }

    func testVerticalDragTiltsWithinLimits() {
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        controller.touchMoved(to: CGPoint(x: 100, y: 3000), time: 0.5)
        XCTAssertEqual(controller.scene.tilt, GlobeScene.maxTilt, accuracy: 1e-9)
        controller.touchMoved(to: CGPoint(x: 100, y: -5000), time: 1)
        XCTAssertEqual(controller.scene.tilt, -GlobeScene.maxTilt, accuracy: 1e-9)
        controller.touchCancelled()
        XCTAssertFalse(controller.isDragging)
        XCTAssertEqual(rests, 1)
    }

    func testReduceMotionCalmsTheSpinAndDropsThePinWithoutAnimating() {
        controller.reducesMotion = true
        XCTAssertEqual(controller.physics, .calm)
        controller.spinRandomly()
        XCTAssertTrue(controller.isSpinning)
        XCTAssertLessThanOrEqual(abs(controller.spin.angularVelocity), GlobePhysics.calm.maxAngularVelocity)

        controller.showPin(at: Spots.paris)
        let pin = controller.scene.pinNode
        XCTAssertEqual(pin?.hasActions, false, "no drop, bounce or ring pulse")
        XCTAssertEqual(pin?.scale.x, 1)
        XCTAssertEqual(Double(simd_length(pin?.simdPosition ?? .zero)), Double(GlobeScene.radius), accuracy: 1e-5)

        controller.reducesMotion = false
        XCTAssertEqual(controller.physics, GlobePhysics())
        controller.showPin(at: Spots.paris)
        XCTAssertEqual(controller.scene.pinNode?.hasActions, true, "the pin drops in when motion is allowed")
    }

    func testFocusTurnsTheGlobeToFaceTheCoordinate() {
        controller.focus(on: Spots.paris, duration: 0)
        XCTAssertEqual(controller.centerCoordinate.longitude, Spots.paris.longitude, accuracy: 1e-6)
        XCTAssertEqual(controller.centerCoordinate.latitude, Spots.paris.latitude, accuracy: 1e-6)
        XCTAssertFalse(controller.isSpinning)
    }

    func testPinShowsAndHides() {
        controller.showPin(at: Spots.paris, animated: false)
        XCTAssertNotNil(controller.scene.pinNode)
        XCTAssertEqual(controller.scene.pinNode?.parent, controller.scene.globeNode)
        let position = controller.scene.pinNode?.simdPosition ?? .zero
        let expected = SphereMath.unitVector(latitude: Spots.paris.latitude, longitude: Spots.paris.longitude)
        XCTAssertEqual(Double(position.x), expected.x, accuracy: 1e-5)
        XCTAssertEqual(Double(position.y), expected.y, accuracy: 1e-5)
        XCTAssertEqual(Double(position.z), expected.z, accuracy: 1e-5)
        controller.hidePin()
        XCTAssertNil(controller.scene.pinNode)
    }

    func testPinOrientationAlignsWithSurfaceNormal() {
        let normal = SIMD3<Float>(0, 0, 1)
        let rotated = GlobeScene.orientation(alignedWith: normal).act(SIMD3<Float>(0, 1, 0))
        XCTAssertEqual(rotated.z, 1, accuracy: 1e-5)
        let down = GlobeScene.orientation(alignedWith: SIMD3<Float>(0, -1, 0)).act(SIMD3<Float>(0, 1, 0))
        XCTAssertEqual(down.y, -1, accuracy: 1e-5)
        let up = GlobeScene.orientation(alignedWith: SIMD3<Float>(0, 1, 0)).act(SIMD3<Float>(0, 1, 0))
        XCTAssertEqual(up.y, 1, accuracy: 1e-5)
    }

    func testSceneGeometryMatchesMesh() throws {
        let geometry = try XCTUnwrap(controller.scene.globeNode.geometry)
        XCTAssertEqual(geometry.sources(for: .vertex).first?.vectorCount, (128 + 1) * (64 + 1))
        XCTAssertEqual(geometry.elements.first?.primitiveCount, 128 * 64 * 2)
        XCTAssertNotNil(geometry.firstMaterial?.diffuse.contents)
    }

    func testHitTestingThroughARealViewFindsTheGlobe() {
        controller.coordinateResolver = nil
        controller.radiusResolver = nil
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        view.scene = controller.scene.scene
        controller.attach(to: view)
        controller.viewDidLayout(size: view.bounds.size)
        let radius = controller.scene.globeRadiusInPoints(in: view)
        XCTAssertGreaterThan(radius, 100)
        XCTAssertLessThan(radius, 200)
        if let hit = controller.scene.coordinate(at: CGPoint(x: 200, y: 200), in: view) {
            XCTAssertEqual(hit.latitude, 35, accuracy: 2)
            XCTAssertEqual(hit.longitude, -95, accuracy: 2)
        }
        XCTAssertNil(controller.scene.coordinate(at: CGPoint(x: 2, y: 2), in: view), "the corner misses the globe")
        controller.detach()
    }
}
