import Foundation

/// The languages Globe Time is written in. English is the source; the others are translations
/// (see docs/TRANSLATION_GUIDE.md). The app follows the language iOS picked for it, which a grown-up
/// can change in the Settings app (Apps › Globe Time › Language).
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case chinese = "zh"
    case hindi = "hi"
    case spanish = "es"
    case arabic = "ar"
    case french = "fr"

    var id: String { rawValue }

    /// The language iOS chose for this app from the user's preferred languages.
    static var current: AppLanguage {
        AppLanguage(localization: Bundle.main.preferredLocalizations.first)
    }

    /// Maps a bundle localization or locale identifier ("zh-Hans", "es-419", "fr_CA") to a language.
    init(localization: String?) {
        let code = (localization ?? "en").lowercased().replacingOccurrences(of: "_", with: "-")
        let prefix = String(code.prefix { $0 != "-" })
        self = AppLanguage(rawValue: prefix) ?? .english
    }

    /// The prefix of translated fact files, e.g. "es" for `es-city-helsinki.json`. Nil for English.
    var contentPrefix: String? { self == .english ? nil : rawValue }

    /// The locale for formatting lists and numbers in this language.
    var locale: Locale {
        switch self {
        case .chinese: return Locale(identifier: "zh-Hans")
        default: return Locale(identifier: rawValue)
        }
    }

    /// The BCP 47 language Apple's voices use, preferred region first.
    var speechLanguage: String {
        switch self {
        case .english: return "en-US"
        case .chinese: return "zh-CN"
        case .hindi: return "hi-IN"
        case .spanish: return "es-MX"
        case .arabic: return "ar-001"
        case .french: return "fr-FR"
        }
    }

    /// Chatterbox Nano and family voices only speak English; other languages use Apple's voice.
    var usesNaturalVoice: Bool { self == .english }

    /// Chinese is written without spaces, so place names inside facts have no word boundaries.
    var separatesWordsWithSpaces: Bool { self != .chinese }

    var isRightToLeft: Bool { self == .arabic }

    /// The language's own name, for grown-ups choosing it.
    var nativeName: String {
        switch self {
        case .english: return "English"
        case .chinese: return "中文"
        case .hindi: return "हिन्दी"
        case .spanish: return "Español"
        case .arabic: return "العربية"
        case .french: return "Français"
        }
    }
}
