import XCTest
@testable import GlobeTime

final class GlobePhysicsTests: XCTestCase {
    private let physics = GlobePhysics()

    func testStepSlowsTheGlobeAndAdvancesTheAngle() {
        let start = GlobeSpinState(angle: 0, angularVelocity: 6)
        let next = physics.step(start, dt: 1.0 / 60.0)
        XCTAssertLessThan(next.angularVelocity, 6)
        XCTAssertGreaterThan(next.angularVelocity, 5)
        XCTAssertGreaterThan(next.angle, 0)
    }

    func testNegativeVelocitySpinsTheOtherWay() {
        let start = GlobeSpinState(angle: 1, angularVelocity: -6)
        let next = physics.step(start, dt: 0.1)
        XCTAssertLessThan(next.angularVelocity, 0)
        XCTAssertLessThan(next.angle, 1)
    }

    func testGlobeEventuallyStops() {
        let seconds = physics.timeToStop(from: physics.maxAngularVelocity)
        XCTAssertGreaterThan(seconds, 3, "a hard flick should spin for a few seconds")
        XCTAssertLessThan(seconds, 15, "but not forever")
        XCTAssertLessThan(physics.timeToStop(from: 1), seconds)
    }

    func testStoppedStateStaysStopped() {
        let still = GlobeSpinState(angle: 2, angularVelocity: 0)
        XCTAssertEqual(physics.step(still, dt: 0.5), still)
        XCTAssertFalse(physics.isSpinning(still))
    }

    func testTinyVelocitySnapsToZero() {
        let crawling = GlobeSpinState(angle: 2, angularVelocity: physics.stopThreshold * 0.5)
        let next = physics.step(crawling, dt: 0.1)
        XCTAssertEqual(next.angularVelocity, 0)
        XCTAssertEqual(next.angle, 2)
    }

    func testAngleWrapsAround() {
        XCTAssertEqual(GlobePhysics.wrap(2 * .pi + 1), 1, accuracy: 1e-9)
        XCTAssertEqual(GlobePhysics.wrap(-1), 2 * .pi - 1, accuracy: 1e-9)
        let state = GlobeSpinState(angle: 2 * .pi - 0.01, angularVelocity: 6)
        let next = physics.step(state, dt: 0.1)
        XCTAssertLessThan(next.angle, 2 * .pi)
        XCTAssertGreaterThanOrEqual(next.angle, 0)
    }

    func testFlickConvertsFingerSpeedToAngularSpeedAndClamps() {
        let still = GlobeSpinState.still
        let gentle = physics.flick(still, velocityPointsPerSecond: 400, globeRadiusPoints: 200)
        XCTAssertEqual(gentle.angularVelocity, 2, accuracy: 1e-9)
        let wild = physics.flick(still, velocityPointsPerSecond: 100_000, globeRadiusPoints: 200)
        XCTAssertEqual(wild.angularVelocity, physics.maxAngularVelocity)
        let wildLeft = physics.flick(still, velocityPointsPerSecond: -100_000, globeRadiusPoints: 200)
        XCTAssertEqual(wildLeft.angularVelocity, -physics.maxAngularVelocity)
    }

    func testTooSlowFlickLeavesGlobeStill() {
        let state = GlobeSpinState(angle: 1, angularVelocity: 0)
        let result = physics.flick(state, velocityPointsPerSecond: 10, globeRadiusPoints: 200)
        XCTAssertEqual(result.angularVelocity, 0)
        XCTAssertEqual(result.angle, 1)
    }

    func testFlickWithZeroRadiusIsIgnored() {
        let state = GlobeSpinState(angle: 1, angularVelocity: 0)
        XCTAssertEqual(physics.flick(state, velocityPointsPerSecond: 500, globeRadiusPoints: 0), state)
    }

    func testDragRotatesByArcLength() {
        let state = GlobeSpinState(angle: 0, angularVelocity: 3)
        let dragged = physics.drag(state, deltaPoints: 100, globeRadiusPoints: 200)
        XCTAssertEqual(dragged.angle, 0.5, accuracy: 1e-9)
        XCTAssertEqual(dragged.angularVelocity, 0, "dragging holds the globe; no momentum until release")
    }

    func testStopKeepsAngle() {
        let stopped = physics.stop(GlobeSpinState(angle: 1.5, angularVelocity: 9))
        XCTAssertEqual(stopped, GlobeSpinState(angle: 1.5, angularVelocity: 0))
    }
}
