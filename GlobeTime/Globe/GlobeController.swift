import Observation
import QuartzCore
import SceneKit

/// Drives the globe: finger drags rotate and tilt it, flicks set it spinning,
/// a touch while spinning stops it and lands the pin, a tap when still also lands.
@MainActor
@Observable
final class GlobeController {
    let scene: GlobeScene
    var physics = GlobePhysics()
    /// Reduce Motion: calmer spins, and the pin and focus turn appear without animating.
    var reducesMotion = false {
        didSet { physics = reducesMotion ? .calm : GlobePhysics() }
    }

    private(set) var spin: GlobeSpinState
    /// True while the globe is turning on its own momentum.
    private(set) var isSpinning = false
    /// True while a finger is dragging the globe.
    private(set) var isDragging = false

    /// Any finger interaction or spin began (the pin should hide, the session resets).
    var onInteractionStarted: (() -> Void)?
    /// The globe came to rest without a landing (momentum ran out or the finger lifted).
    var onRest: (() -> Void)?
    /// A finger stopped the spinning globe, or tapped the still globe, here.
    var onLanding: ((GeoCoordinate) -> Void)?

    /// Test hooks: SceneKit hit testing needs a live view, so tests can supply their own.
    var coordinateResolver: ((CGPoint) -> GeoCoordinate?)?
    var radiusResolver: (() -> Double)?

    private weak var view: SCNView?
    private var displayLink: CADisplayLink?
    private var lastTick: CFTimeInterval?
    private var generator: any RandomNumberGenerator

    private struct DragTracker {
        let startPoint: CGPoint
        let startTime: TimeInterval
        var lastPoint: CGPoint
        var lastTime: TimeInterval
        var velocityX: Double = 0
        var distance: Double = 0
    }

    private var drag: DragTracker?
    static let tapMaximumDistance = 14.0
    static let tapMaximumDuration = 0.4

    init(scene: GlobeScene, initialCenter: GeoCoordinate, generator: any RandomNumberGenerator = SystemRandomNumberGenerator()) {
        self.scene = scene
        self.generator = generator
        let angle = GlobePhysics.wrap(SphereMath.spinAngle(facingLongitude: initialCenter.longitude))
        spin = GlobeSpinState(angle: angle, angularVelocity: 0)
        scene.spinAngle = angle
        scene.tilt = SphereMath.tiltAngle(facingLatitude: initialCenter.latitude, maxTilt: GlobeScene.maxTilt)
    }

    /// The coordinate currently at the center of the screen.
    var centerCoordinate: GeoCoordinate {
        GeoCoordinate(latitude: scene.tilt * 180 / .pi, longitude: -spin.angle * 180 / .pi)
    }

    // MARK: - View lifecycle

    func attach(to view: SCNView) {
        self.view = view
        view.pointOfView = scene.cameraNode
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    func detach() {
        displayLink?.invalidate()
        displayLink = nil
        view = nil
    }

    func viewDidLayout(size: CGSize) {
        scene.fit(to: size)
    }

    // MARK: - Spinning

    /// The "Spin!" button: a random, lively spin in a random direction.
    func spinRandomly() {
        let slowest = min(6, physics.maxAngularVelocity / 2)
        let speed = Double.random(in: slowest...physics.maxAngularVelocity, using: &generator)
        let direction: Double = Bool.random(using: &generator) ? 1 : -1
        setAngularVelocity(speed * direction)
    }

    func setAngularVelocity(_ velocity: Double) {
        drag = nil
        isDragging = false
        spin = GlobeSpinState(angle: spin.angle, angularVelocity: velocity)
        onInteractionStarted?()
        updateSpinningFlag()
    }

    private func updateSpinningFlag() {
        let nowSpinning = physics.isSpinning(spin)
        if nowSpinning != isSpinning {
            isSpinning = nowSpinning
            if !nowSpinning && !isDragging {
                onRest?()
            }
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        defer { lastTick = link.timestamp }
        guard let last = lastTick, isSpinning else { return }
        let dt = min(0.05, max(0, link.timestamp - last))
        spin = physics.step(spin, dt: dt)
        scene.spinAngle = spin.angle
        updateSpinningFlag()
    }

    // MARK: - Touches

    private func coordinate(at point: CGPoint) -> GeoCoordinate? {
        if let coordinateResolver { return coordinateResolver(point) }
        guard let view else { return nil }
        return scene.coordinate(at: point, in: view)
    }

    private var globeRadiusPoints: Double {
        if let radiusResolver { return radiusResolver() }
        guard let view else { return 200 }
        return scene.globeRadiusInPoints(in: view)
    }

    func touchBegan(at point: CGPoint, time: TimeInterval) {
        if isSpinning {
            // A fingertip stops a real globe dead; wherever it touched is the landing.
            spin = physics.stop(spin)
            isSpinning = false
            drag = nil
            if let coordinate = coordinate(at: point) {
                onLanding?(coordinate)
            } else {
                onRest?()
            }
            return
        }
        drag = DragTracker(startPoint: point, startTime: time, lastPoint: point, lastTime: time)
    }

    func touchMoved(to point: CGPoint, time: TimeInterval) {
        guard var tracker = drag else { return }
        let dx = Double(point.x - tracker.lastPoint.x)
        let dy = Double(point.y - tracker.lastPoint.y)
        let dt = max(1.0 / 240.0, time - tracker.lastTime)
        tracker.distance += hypot(dx, dy)
        tracker.velocityX = tracker.velocityX * 0.5 + (dx / dt) * 0.5
        tracker.lastPoint = point
        tracker.lastTime = time
        drag = tracker

        if !isDragging && tracker.distance > GlobeController.tapMaximumDistance {
            isDragging = true
            onInteractionStarted?()
        }
        guard isDragging else { return }
        let radius = globeRadiusPoints
        spin = physics.drag(spin, deltaPoints: dx, globeRadiusPoints: radius)
        scene.spinAngle = spin.angle
        scene.tilt = max(-GlobeScene.maxTilt, min(GlobeScene.maxTilt, scene.tilt + dy / radius))
    }

    func touchEnded(at point: CGPoint, time: TimeInterval) {
        guard let tracker = drag else { return }
        drag = nil
        let duration = time - tracker.startTime
        if !isDragging {
            if tracker.distance <= GlobeController.tapMaximumDistance, duration <= GlobeController.tapMaximumDuration,
               let coordinate = coordinate(at: point) {
                onLanding?(coordinate)
            }
            return
        }
        isDragging = false
        spin = physics.flick(spin, velocityPointsPerSecond: tracker.velocityX, globeRadiusPoints: globeRadiusPoints)
        if physics.isSpinning(spin) {
            isSpinning = true
        } else {
            onRest?()
        }
    }

    func touchCancelled() {
        drag = nil
        if isDragging {
            isDragging = false
            onRest?()
        }
    }

    // MARK: - Pin and focus

    func showPin(at coordinate: GeoCoordinate, animated: Bool = true) {
        scene.showPin(at: coordinate, animated: animated && !reducesMotion)
    }

    func hidePin() {
        scene.hidePin()
    }

    /// Gently turns the globe so the pin faces the viewer (at once, when motion is reduced).
    func focus(on coordinate: GeoCoordinate, duration: TimeInterval = 0.9) {
        let result = scene.animateToFace(coordinate, duration: reducesMotion ? 0 : duration)
        spin = GlobeSpinState(angle: result.spin, angularVelocity: 0)
    }
}
