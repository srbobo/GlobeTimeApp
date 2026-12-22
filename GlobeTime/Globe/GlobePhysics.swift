import Foundation

/// Rotation about the globe's axis.
struct GlobeSpinState: Equatable, Sendable {
    /// Radians about +Y.
    var angle: Double
    /// Radians per second (positive spins the front of the globe to the right).
    var angularVelocity: Double

    static let still = GlobeSpinState(angle: 0, angularVelocity: 0)
}

/// Models a real desk globe: a flick sets it spinning, bearing friction and air
/// drag slow it down, and a fingertip stops it instantly.
struct GlobePhysics: Equatable, Sendable {
    /// Exponential drag coefficient (1/s). Higher stops sooner.
    var drag: Double = 0.45
    /// Constant bearing friction (rad/s²) so the globe always comes to rest.
    var bearingFriction: Double = 0.25
    /// Velocities below this count as stopped.
    var stopThreshold: Double = 0.08
    /// Hard cap so a wild flick stays fun rather than a blur.
    var maxAngularVelocity: Double = 14
    /// Flicks slower than this leave the globe where it is.
    var minimumFlickVelocity: Double = 0.4

    /// For Reduce Motion: a slower top speed and more drag, so spins are shorter and never a blur.
    static let calm = GlobePhysics(drag: 0.9, bearingFriction: 0.5, maxAngularVelocity: 5)

    func isSpinning(_ state: GlobeSpinState) -> Bool {
        abs(state.angularVelocity) >= stopThreshold
    }

    /// Advance the simulation by `dt` seconds.
    func step(_ state: GlobeSpinState, dt: Double) -> GlobeSpinState {
        guard dt > 0, isSpinning(state) else {
            return GlobeSpinState(angle: state.angle, angularVelocity: 0)
        }
        let sign: Double = state.angularVelocity >= 0 ? 1 : -1
        var speed = abs(state.angularVelocity)
        speed *= exp(-drag * dt)
        speed -= bearingFriction * dt
        if speed < stopThreshold {
            return GlobeSpinState(angle: state.angle, angularVelocity: 0)
        }
        let angle = state.angle + sign * speed * dt
        return GlobeSpinState(angle: GlobePhysics.wrap(angle), angularVelocity: sign * speed)
    }

    /// Finger dragging across the globe: rotate so the surface follows the finger.
    func drag(_ state: GlobeSpinState, deltaPoints: Double, globeRadiusPoints: Double) -> GlobeSpinState {
        guard globeRadiusPoints > 0 else { return state }
        let angle = state.angle + deltaPoints / globeRadiusPoints
        return GlobeSpinState(angle: GlobePhysics.wrap(angle), angularVelocity: 0)
    }

    /// Release after a drag with the given horizontal finger velocity (points/s).
    func flick(_ state: GlobeSpinState, velocityPointsPerSecond: Double, globeRadiusPoints: Double) -> GlobeSpinState {
        guard globeRadiusPoints > 0 else { return state }
        var angular = velocityPointsPerSecond / globeRadiusPoints
        if abs(angular) < minimumFlickVelocity {
            return GlobeSpinState(angle: state.angle, angularVelocity: 0)
        }
        angular = max(-maxAngularVelocity, min(maxAngularVelocity, angular))
        return GlobeSpinState(angle: state.angle, angularVelocity: angular)
    }

    /// Finger touches the spinning globe: it stops dead.
    func stop(_ state: GlobeSpinState) -> GlobeSpinState {
        GlobeSpinState(angle: state.angle, angularVelocity: 0)
    }

    /// Seconds until a spin at `angularVelocity` comes to rest (for tuning and tests).
    func timeToStop(from angularVelocity: Double, dt: Double = 1.0 / 60.0) -> Double {
        var state = GlobeSpinState(angle: 0, angularVelocity: angularVelocity)
        var elapsed = 0.0
        while isSpinning(state) && elapsed < 120 {
            state = step(state, dt: dt)
            elapsed += dt
        }
        return elapsed
    }

    static func wrap(_ angle: Double) -> Double {
        var value = angle.truncatingRemainder(dividingBy: 2 * .pi)
        if value < 0 { value += 2 * .pi }
        return value
    }
}
