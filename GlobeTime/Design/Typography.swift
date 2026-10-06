import SwiftUI

/// Rounded, chunky type that feels playful without bundling a font file.
enum Typography {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func body(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    static func caption(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}

/// A soft pill button that squishes when pressed.
struct BubbleButtonStyle: ButtonStyle {
    var fill: Color = Palette.coral.color
    var foreground: Color = .white
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? Typography.body(15) : Typography.title(18))
            .foregroundStyle(foreground)
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, compact ? 9 : 14)
            .background(
                Capsule(style: .continuous)
                    .fill(fill)
                    .shadow(color: fill.opacity(0.45), radius: configuration.isPressed ? 2 : 8, y: configuration.isPressed ? 1 : 4)
            )
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Frosted card used for the bottom panel.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Palette.card.color)
                    .shadow(color: Palette.ink.color.opacity(0.12), radius: 16, y: 6)
            )
    }
}

extension View {
    func cardBackground() -> some View {
        modifier(CardBackground())
    }
}
