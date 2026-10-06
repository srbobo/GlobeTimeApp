import SwiftUI

/// A color as four 0...1 components. Platform-neutral so the texture renderer
/// and tests can use it without SwiftUI.
struct RGBAColor: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// `0xRRGGBB`
    init(hex: UInt32, alpha: Double = 1) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
        self.alpha = alpha
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    /// Relative luminance (sRGB approximation) used to pick readable text colors.
    var luminance: Double {
        0.2126 * red + 0.7152 * green + 0.0722 * blue
    }
}

/// The pastel palette used throughout the app and on the globe texture.
enum Palette {
    // Map
    static let ocean = RGBAColor(hex: 0xB9E2F5)
    static let oceanDeep = RGBAColor(hex: 0xA8D6EE)
    static let border = RGBAColor(hex: 0xFFFFFF, alpha: 0.85)
    static let stateBorder = RGBAColor(hex: 0xFFFFFF, alpha: 0.55)
    static let land: [RGBAColor] = [
        RGBAColor(hex: 0xBDE8C7), // mint
        RGBAColor(hex: 0xFAD4B8), // peach
        RGBAColor(hex: 0xD9CCF2), // lavender
        RGBAColor(hex: 0xF8E9A8), // butter
        RGBAColor(hex: 0xF7C6D0), // pink
        RGBAColor(hex: 0xCFE5B8), // sage
    ]

    // UI
    static let skyTop = RGBAColor(hex: 0xFDF4FF)
    static let skyBottom = RGBAColor(hex: 0xE3F2FF)
    static let card = RGBAColor(hex: 0xFFFFFF, alpha: 0.92)
    static let ink = RGBAColor(hex: 0x4A3B5C)
    static let inkSoft = RGBAColor(hex: 0x7A6B8C)
    static let coral = RGBAColor(hex: 0xFF8FA3)
    static let cream = RGBAColor(hex: 0xFFF6E5)
    static let sunshine = RGBAColor(hex: 0xFFE08A)
    static let mint = RGBAColor(hex: 0xA8E6CF)
    static let lavender = RGBAColor(hex: 0xC9B8F5)
    static let sky = RGBAColor(hex: 0x9ED5F2)
    static let peach = RGBAColor(hex: 0xFFC9A3)

    static func landColor(index: Int) -> RGBAColor {
        land[((index % land.count) + land.count) % land.count]
    }

    static func chipColor(for level: GeoLevel) -> RGBAColor {
        switch level {
        case .continent: return mint
        case .ocean: return sky
        case .country: return peach
        case .state: return lavender
        case .city: return sunshine
        }
    }
}
