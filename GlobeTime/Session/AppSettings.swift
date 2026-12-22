import Foundation
import Observation

/// Grown-up settings: voice, reading speed, voice engine, whether facts read automatically, and accessible mode.
@MainActor
@Observable
final class AppSettings {
    enum Keys {
        static let voiceId = "settings.voiceId"
        static let voiceSpeed = "settings.voiceSpeed"
        static let autoRead = "settings.autoRead"
        static let voiceEngine = "settings.voiceEngine"
        static let accessibleMode = "settings.accessibleMode"
        /// Set when the natural voice measured too slow on this device.
        static let naturalVoiceTooSlow = "voice.naturalTooSlow"
        /// Written by versions that used Apple's system voices; removed on launch.
        static let legacyKeys = ["settings.voiceIdentifier", "settings.speechRate"]
    }

    private let store: KeyValueStoring

    /// A `VoiceChoice.id`. An id that no longer exists reads with the default narrator.
    var voiceId: String {
        didSet { store.set(voiceId, forKey: Keys.voiceId) }
    }

    var voiceSpeed: Double {
        didSet { store.set(voiceSpeed, forKey: Keys.voiceSpeed) }
    }

    var autoRead: Bool {
        didSet { store.set(autoRead, forKey: Keys.autoRead) }
    }

    /// Natural AI voice, Apple's voice, or whichever this device handles (the default).
    var voiceEngine: VoiceEnginePreference {
        didSet { store.set(voiceEngine.rawValue, forKey: Keys.voiceEngine) }
    }

    /// Accessible mode: the globe ignores touches, and a Spin button turns it and stops it by itself.
    var accessibleMode: Bool {
        didSet { store.set(accessibleMode, forKey: Keys.accessibleMode) }
    }

    var naturalVoiceTooSlow: Bool {
        didSet { store.set(naturalVoiceTooSlow, forKey: Keys.naturalVoiceTooSlow) }
    }

    init(store: KeyValueStoring) {
        self.store = store
        for key in Keys.legacyKeys { store.set(nil as String?, forKey: key) }
        voiceId = store.string(forKey: Keys.voiceId) ?? VoiceCatalog.defaultVoiceId
        voiceSpeed = store.double(forKey: Keys.voiceSpeed) ?? VoiceSettings.default.speed
        autoRead = store.bool(forKey: Keys.autoRead) ?? true
        voiceEngine = store.string(forKey: Keys.voiceEngine).flatMap(VoiceEnginePreference.init(rawValue:)) ?? .automatic
        naturalVoiceTooSlow = store.bool(forKey: Keys.naturalVoiceTooSlow) ?? false
        accessibleMode = store.bool(forKey: Keys.accessibleMode) ?? false
    }

    var voiceSettings: VoiceSettings {
        VoiceSettings(voiceId: voiceId, speed: voiceSpeed)
    }
}
