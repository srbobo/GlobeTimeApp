import SwiftUI

extension EnvironmentValues {
    /// True when the reader turned on Reduce Motion (or a UI test launched with `-reduceMotion`).
    /// Views read this instead of `accessibilityReduceMotion` so tests can switch it on.
    @Entry var reducesMotion = false
}

/// Swaps springs, bounces and slides for plain fades when motion is reduced.
enum Motion {
    /// How long the fade that replaces a reduced animation lasts.
    static let reducedDuration: TimeInterval = 0.2

    static func animation(_ animation: Animation, reduced: Bool) -> Animation {
        reduced ? .easeInOut(duration: reducedDuration) : animation
    }

    static func transition(_ transition: AnyTransition, reduced: Bool) -> AnyTransition {
        reduced ? .opacity : transition
    }

    /// How much a button shrinks while pressed; it stays put when motion is reduced.
    static func pressedScale(_ scale: CGFloat, isPressed: Bool, reduced: Bool) -> CGFloat {
        isPressed && !reduced ? scale : 1
    }
}

/// Publishes `\.reducesMotion` from the system setting, or from the launch override.
struct ReducedMotionReader: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var systemReducesMotion
    let forced: Bool

    func body(content: Content) -> some View {
        content.environment(\.reducesMotion, systemReducesMotion || forced)
    }
}
