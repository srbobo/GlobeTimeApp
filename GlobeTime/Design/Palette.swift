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
    /// Pastel coral for fills and shapes only: it is too light for words or icons (2.2:1 on white).
    static let coral = RGBAColor(hex: 0xFF8FA3)
    /// Coral dark enough for words, icons, selection outlines, and buttons with white words
    /// (5.3:1 on white, 4.9:1 on cream), for the App Store's Sufficient Contrast label.
    static let coralDeep = RGBAColor(hex: 0xBF3B5E)
    /// Outline that lets a filled yellow star stand out from a cream or white card (3.6:1).
    static let starGold = RGBAColor(hex: 0xA87A1E)
    static let cream = RGBAColor(hex: 0xFFF6E5)
    static let sunshine = RGBAColor(hex: 0xFFE08A)
    static let mint = RGBAColor(hex: 0xA8E6CF)
    static let lavender = RGBAColor(hex: 0xC9B8F5)
    static let sky = RGBAColor(hex: 0x9ED5F2)
    static let peach = RGBAColor(hex: 0xFFC9A3)

    /// Explorer avatar colors.
    enum Avatar {
        static let skin = RGBAColor(hex: 0xF4C9A3)
        static let cheek = RGBAColor(hex: 0xF79AA6, alpha: 0.55)
        static let boyHair = RGBAColor(hex: 0x7A4E2D)
        static let girlHair = RGBAColor(hex: 0x8E5A30)
        static let hat = RGBAColor(hex: 0xEBD7A6)
        static let hatBrim = RGBAColor(hex: 0xD9BF86)
        static let hatBand = RGBAColor(hex: 0xB98F55)
        static let shirt = RGBAColor(hex: 0xDCCBA0)
        static let shirtShade = RGBAColor(hex: 0xC6B286)
        static let shorts = RGBAColor(hex: 0xB79C6B)
        static let boots = RGBAColor(hex: 0x9C6B43)
        static let backpack = RGBAColor(hex: 0x9CC98A)
        static let brass = RGBAColor(hex: 0xE7C36B)
        static let brassShade = RGBAColor(hex: 0xC99A3B)
        static let lens = RGBAColor(hex: 0xBFE6F7)
        static let outline = RGBAColor(hex: 0x4A3B5C)
        static let white = RGBAColor(hex: 0xFFFFFF)
        static let boyBackdrop = RGBAColor(hex: 0xCFE8F7)
        static let girlBackdrop = RGBAColor(hex: 0xFBD9E1)
        static let boyScarf = RGBAColor(hex: 0x7CC4EA)
        static let girlScarf = RGBAColor(hex: 0xFF8FA3)
        static let ground = RGBAColor(hex: 0xBDE8C7)
    }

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
