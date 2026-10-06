import Foundation

/// Platform-neutral description of an installed voice.
struct VoiceDescriptor: Hashable, Identifiable, Sendable {
    let identifier: String
    let name: String
    let language: String
    /// 0 = default, 1 = enhanced, 2 = premium (neural).
    let qualityRank: Int
    let isNovelty: Bool

    var id: String { identifier }

    var qualityTitle: String {
        switch qualityRank {
        case 2: return "Premium"
        case 1: return "Enhanced"
        default: return "Standard"
        }
    }
}

/// Picks the most natural sounding voice available on the device.
enum VoiceSelector {
    /// Eloquence and novelty voices sound robotic; skip them unless nothing else exists.
    static let roboticNames: Set<String> = [
        "Eddy", "Flo", "Grandma", "Grandpa", "Reed", "Rocko", "Sandy", "Shelley",
        "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos", "Good News",
        "Jester", "Organ", "Superstar", "Trinoids", "Whisper", "Wobble", "Zarvox", "Fred",
        "Junior", "Kathy", "Ralph",
    ]

    static func isPreferred(_ voice: VoiceDescriptor) -> Bool {
        !voice.isNovelty && !roboticNames.contains(voice.name)
    }

    /// English voices suitable for children, best first.
    static func rankedVoices(from voices: [VoiceDescriptor], languagePrefix: String = "en") -> [VoiceDescriptor] {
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

    /// The saved voice if it is still installed, otherwise the best ranked one.
    static func bestVoice(from voices: [VoiceDescriptor], preferredIdentifier: String?) -> VoiceDescriptor? {
        if let preferred = preferredIdentifier, let match = voices.first(where: { $0.identifier == preferred }) {
            return match
        }
        return rankedVoices(from: voices).first ?? voices.first
    }
}
