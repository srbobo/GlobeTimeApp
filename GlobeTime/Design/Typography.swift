import SwiftUI

/// Rounded, chunky type that feels playful without bundling a font file.
///
/// Every size in the app is a size at the default text setting. Text grows and shrinks with the
/// system's text size setting (Dynamic Type) along Apple's Body curve, capped per style so a
/// 40-point headline doesn't swamp a phone at the largest accessibility sizes. Use `.appFont` for
/// text and `.scaledFont` for symbols and emoji; fixed `.system(size:)` fonts fail the linter.
enum Typography {
    enum Style: CaseIterable {
        case display, title, body, caption

        var weight: Font.Weight {
            switch self {
            case .display: return .heavy
            case .title, .caption: return .bold
            case .body: return .semibold
            }
        }

        /// Big type is already big, so it grows less. Every style still reaches double size,
        /// the bar Apple sets for claiming Larger Text support.
        var maximumScale: CGFloat {
            switch self {
            case .display, .title: return 2
            case .body, .caption: return 2.6
            }
        }
    }

    static let symbolMaximumScale: CGFloat = 2

    /// How much bigger text is at `dynamicTypeSize` than at the default (Large) setting, on Apple's Body curve.
    static func scale(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let base: CGFloat = 17
        return UIFontMetrics(forTextStyle: .body).scaledValue(for: base, compatibleWith: traits) / base
    }

    /// The point size to draw `size` at for this text setting, never more than `maximumScale` times bigger.
    static func scaledSize(_ size: CGFloat, for dynamicTypeSize: DynamicTypeSize, maximumScale: CGFloat) -> CGFloat {
        size * min(scale(for: dynamicTypeSize), maximumScale)
    }
}

/// Shows a label's icon, its title, or both: tight rows drop one at the largest text sizes.
/// Give an icon-only button an `accessibilityLabel`, since VoiceOver can't read a hidden title.
struct AdaptiveLabelStyle: LabelStyle {
    var showsIcon = true
    var showsTitle = true

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if showsIcon && showsTitle {
            Label(configuration)
        } else if showsIcon {
            configuration.icon
        } else {
            configuration.title
        }
    }
}

/// Applies a rounded font that follows the reader's text size setting.
private struct ScaledFont: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let maximumScale: CGFloat

    func body(content: Content) -> some View {
        let points = Typography.scaledSize(size, for: dynamicTypeSize, maximumScale: maximumScale)
        content.font(.system(size: points, weight: weight, design: design))
    }
}

extension View {
    /// The app's rounded type in `style`, `size` points at the default text setting.
    func appFont(_ style: Typography.Style, _ size: CGFloat) -> some View {
        modifier(ScaledFont(size: size, weight: style.weight, design: .rounded, maximumScale: style.maximumScale))
    }

    /// A system font for SF Symbols and emoji that grows with the text around it.
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design, maximumScale: Typography.symbolMaximumScale))
    }
}

/// A soft pill button that squishes when pressed.
struct BubbleButtonStyle: ButtonStyle {
    var fill: Color = Palette.coralDeep.color
    var foreground: Color = .white
    var compact = false
    @Environment(\.reducesMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appFont(compact ? .body : .title, compact ? 15 : 18)
            .foregroundStyle(foreground)
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, compact ? 9 : 14)
            .background(
                Capsule(style: .continuous)
                    .fill(fill)
                    .shadow(color: fill.opacity(0.45), radius: configuration.isPressed ? 2 : 8, y: configuration.isPressed ? 1 : 4)
            )
            .scaleEffect(Motion.pressedScale(0.94, isPressed: configuration.isPressed, reduced: reducesMotion))
            .opacity(configuration.isPressed && reducesMotion ? 0.75 : 1)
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
