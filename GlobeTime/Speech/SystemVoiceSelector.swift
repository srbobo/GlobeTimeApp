import Foundation

/// Platform-neutral description of an installed Apple voice.
struct SystemVoiceDescriptor: Hashable, Sendable {
    let identifier: String
    let name: String
    let language: String
    /// 0 = default, 1 = enhanced, 2 = premium.
    let qualityRank: Int
    let isNovelty: Bool
}

/// Picks the most natural-sounding English voice installed, for devices that cannot run
/// the natural AI voice. Grown-ups can add Enhanced or Premium voices in the Settings app
/// (Accessibility › Spoken Content › Voices), and Globe Time uses the best one it finds.
enum SystemVoiceSelector {
    /// Eloquence and novelty voices sound robotic; skip them unless nothing else exists.
    static let roboticNames: Set<String> = [
        "Eddy", "Flo", "Grandma", "Grandpa", "Reed", "Rocko", "Sandy", "Shelley",
        "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos", "Good News",
        "Jester", "Organ", "Superstar", "Trinoids", "Whisper", "Wobble", "Zarvox", "Fred",
        "Junior", "Kathy", "Ralph",
    ]

    static func isPreferred(_ voice: SystemVoiceDescriptor) -> Bool {
        !voice.isNovelty && !roboticNames.contains(voice.name)
    }

    /// English voices, best first: natural before robotic, higher quality, then US English.
    static func ranked(_ voices: [SystemVoiceDescriptor], languagePrefix: String = "en") -> [SystemVoiceDescriptor] {
        voices
            .filter { $0.language.lowercased().hasPrefix(languagePrefix.lowercased()) }
            .sorted { lhs, rhs in
                let lhsPreferred = isPreferred(lhs), rhsPreferred = isPreferred(rhs)
                if lhsPreferred != rhsPreferred { return lhsPreferred }
                if lhs.qualityRank != rhs.qualityRank { return lhs.qualityRank > rhs.qualityRank }
                let lhsUS = lhs.language == "en-US", rhsUS = rhs.language == "en-US"
                if lhsUS != rhsUS { return lhsUS }
                return lhs.name < rhs.name
            }
    }

    static func best(from voices: [SystemVoiceDescriptor]) -> SystemVoiceDescriptor? {
        ranked(voices).first
    }
}

/// How a narrator tone sounds through Apple's voice: the same pace and pauses the natural
/// voice uses, with a small pitch change in place of Chatterbox's sampling temperature.
extension VoiceTone {
    var systemPitch: Float {
        switch self {
        case .storyteller: return 1.0
        case .bedtime: return 0.94
        case .adventure: return 1.08
        }
    }
}
