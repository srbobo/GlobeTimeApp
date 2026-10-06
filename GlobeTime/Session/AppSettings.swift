import Foundation
import Observation

/// Grown-up settings: voice, reading speed, and whether facts read automatically.
@MainActor
@Observable
final class AppSettings {
    enum Keys {
        static let voiceIdentifier = "settings.voiceIdentifier"
        static let speechRate = "settings.speechRate"
        static let autoRead = "settings.autoRead"
    }

    private let store: KeyValueStoring

    var voiceIdentifier: String? {
        didSet { store.set(voiceIdentifier, forKey: Keys.voiceIdentifier) }
    }

    var speechRate: Double {
        didSet { store.set(speechRate, forKey: Keys.speechRate) }
    }

    var autoRead: Bool {
        didSet { store.set(autoRead, forKey: Keys.autoRead) }
    }

    init(store: KeyValueStoring) {
        self.store = store
        voiceIdentifier = store.string(forKey: Keys.voiceIdentifier)
        speechRate = store.double(forKey: Keys.speechRate) ?? VoiceSettings.default.rate
        autoRead = store.bool(forKey: Keys.autoRead) ?? true
    }

    var voiceSettings: VoiceSettings {
        VoiceSettings(voiceIdentifier: voiceIdentifier, rate: speechRate, pitch: VoiceSettings.default.pitch)
    }
}
