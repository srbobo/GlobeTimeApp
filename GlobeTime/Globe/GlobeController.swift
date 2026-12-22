import Observation
import QuartzCore
import SceneKit

/// Drives the globe: finger drags rotate and tilt it, flicks set it spinning,
/// a touch while spinning stops it and lands the pin, a tap when still also lands.
/// In accessible mode it ignores fingers: a button spin slows to a stop by itself after
/// `autoSpinDuration` and lands on a random spot the child can see.
@MainActor
@Observable
final class GlobeController {
    let scene: GlobeScene
    var physics = GlobePhysics()
    /// Accessible mode turns this off: touches on the globe do nothing, and only the Spin button turns it.
    var acceptsTouches = true {
        didSet {
            guard !acceptsTouches else { return }
            drag = nil
            isDragging = false
        }
    }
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

    /// A button spin in accessible mode: it slows evenly from `startVelocity` to a stop.
    private struct AutoSpin {
        let startVelocity: Double
        var elapsed: TimeInterval = 0
    }

    private var autoSpin: AutoSpin?
    /// Seconds a button spin turns before it stops by itself.
    static let autoSpinDuration: TimeInterval = 4
    /// Button spins land within this many degrees of the screen's center, well inside the visible half.
    static let autoLandingMaxDegrees = 50.0
    /// True while a button spin is turning toward its automatic stop.
    var isAutoSpinning: Bool { autoSpin != nil }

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

    /// Accessible mode's Spin button: turns the globe at a random speed and direction, then lands by itself.
    func spinAndStopByItself() {
        let fastest = reducesMotion ? GlobePhysics.calm.maxAngularVelocity * 0.7 : 8
        let speed = Double.random(in: (fastest * 0.6)...fastest, using: &generator)
        let direction: Double = Bool.random(using: &generator) ? 1 : -1
        drag = nil
        isDragging = false
        autoSpin = AutoSpin(startVelocity: speed * direction)
        spin = GlobeSpinState(angle: spin.angle, angularVelocity: speed * direction)
        isSpinning = true
        onInteractionStarted?()
    }

    /// A random coordinate within `autoLandingMaxDegrees` of the screen's center, spread evenly over that cap.
    func randomVisibleCoordinate() -> GeoCoordinate {
        let maxAngle = GlobeController.autoLandingMaxDegrees * .pi / 180
        let cosine = Double.random(in: cos(maxAngle)...1, using: &generator)
        let bearing = Double.random(in: 0..<(2 * .pi), using: &generator)
        return SphereMath.destination(from: centerCoordinate, angularDistance: acos(cosine), bearing: bearing)
    }

    func setAngularVelocity(_ velocity: Double) {
        autoSpin = nil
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
        guard let last = lastTick else { return }
        advance(by: min(0.05, max(0, link.timestamp - last)))
    }

    /// Moves the spinning globe on by `dt` seconds (the display link calls this every frame).
    func advance(by dt: TimeInterval) {
        guard isSpinning else { return }
        if var auto = autoSpin {
            auto.elapsed += dt
            guard auto.elapsed < GlobeController.autoSpinDuration else {
                finishAutoSpin()
                return
            }
            autoSpin = auto
            let velocity = auto.startVelocity * (1 - auto.elapsed / GlobeController.autoSpinDuration)
            spin = GlobeSpinState(angle: GlobePhysics.wrap(spin.angle + velocity * dt), angularVelocity: velocity)
            scene.spinAngle = spin.angle
            return
        }
        spin = physics.step(spin, dt: dt)
        scene.spinAngle = spin.angle
        updateSpinningFlag()
    }

    private func finishAutoSpin() {
        autoSpin = nil
        spin = physics.stop(spin)
        isSpinning = false
        onLanding?(randomVisibleCoordinate())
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
        guard acceptsTouches else { return }
        if isSpinning {
            autoSpin = nil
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
        guard acceptsTouches, var tracker = drag else { return }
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
