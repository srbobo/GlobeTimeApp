import Foundation

/// How a voice delivers a fact. Chatterbox Nano has no emotion dial, so a tone is
/// a blend of sampling (how adventurous each phrase is), pauses, and pace.
enum VoiceTone: String, CaseIterable, Codable, Sendable {
    case storyteller
    case bedtime
    case adventure

    var title: String {
        switch self {
        case .storyteller: return String(localized: "Storyteller", comment: "Voice tone name")
        case .bedtime: return String(localized: "Bedtime", comment: "Voice tone name")
        case .adventure: return String(localized: "Adventure", comment: "Voice tone name")
        }
    }

    var detail: String {
        switch self {
        case .storyteller: return String(localized: "Warm and clear")
        case .bedtime: return String(localized: "Slow and calm, with long pauses")
        case .adventure: return String(localized: "Bright and lively")
        }
    }

    /// Sampling temperature: lower is steadier, higher is more expressive.
    var temperature: Float {
        switch self {
        case .storyteller: return 0.8
        case .bedtime: return 0.6
        case .adventure: return 0.95
        }
    }

    /// Silence after each sentence, in seconds.
    var sentencePause: Double {
        switch self {
        case .storyteller: return 0.35
        case .bedtime: return 0.7
        case .adventure: return 0.2
        }
    }

    /// Silence after each comma, in seconds (0 keeps a clause inside its sentence).
    var commaPause: Double {
        self == .bedtime ? 0.15 : 0
    }

    /// Multiplies the grown-up's reading speed.
    var pace: Double {
        switch self {
        case .storyteller: return 1.0
        case .bedtime: return 0.92
        case .adventure: return 1.06
        }
    }
}

/// One entry in the Settings voice picker.
struct VoiceChoice: Identifiable, Hashable, Sendable {
    enum Source: Hashable, Sendable {
        /// Chatterbox's own built-in narrator.
        case narrator
        /// A voice a grown-up recorded on this device.
        case family(UUID)
    }

    let id: String
    let name: String
    let detail: String
    let source: Source
    let tone: VoiceTone
}

/// The voices Globe Time can read with: the built-in narrator in each tone, then family voices.
enum VoiceCatalog {
    static let narratorPrefix = "narrator."
    static let familyPrefix = "family."
    static let defaultVoiceId = narratorPrefix + VoiceTone.storyteller.rawValue

    static var narrators: [VoiceChoice] {
        VoiceTone.allCases.map { tone in
            VoiceChoice(id: narratorPrefix + tone.rawValue,
                        name: String(localized: "Narrator · \(tone.title)", comment: "Voice picker entry, e.g. Narrator · Bedtime"),
                        detail: tone.detail, source: .narrator, tone: tone)
        }
    }

    static func familyChoice(for voice: FamilyVoice) -> VoiceChoice {
        VoiceChoice(id: familyPrefix + voice.id.uuidString, name: voice.name, detail: String(localized: "Recorded family voice"),
                    source: .family(voice.id), tone: .storyteller)
    }

    static func choices(family: [FamilyVoice]) -> [VoiceChoice] {
        narrators + family.map(familyChoice(for:))
    }

    /// The choice for `id`, or the default narrator when it no longer exists
    /// (a deleted family voice, or a system voice saved by an older version).
    static func choice(id: String?, family: [FamilyVoice]) -> VoiceChoice {
        let all = choices(family: family)
        return all.first { $0.id == id } ?? all[0]
    }
}
