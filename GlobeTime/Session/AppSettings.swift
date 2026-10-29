import Foundation
import Observation

/// Grown-up settings: voice, reading speed, and whether facts read automatically.
@MainActor
@Observable
final class AppSettings {
    enum Keys {
        static let voiceId = "settings.voiceId"
        static let voiceSpeed = "settings.voiceSpeed"
        static let autoRead = "settings.autoRead"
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

    init(store: KeyValueStoring) {
        self.store = store
        for key in Keys.legacyKeys { store.set(nil as String?, forKey: key) }
        voiceId = store.string(forKey: Keys.voiceId) ?? VoiceCatalog.defaultVoiceId
        voiceSpeed = store.double(forKey: Keys.voiceSpeed) ?? VoiceSettings.default.speed
        autoRead = store.bool(forKey: Keys.autoRead) ?? true
    }

    var voiceSettings: VoiceSettings {
        VoiceSettings(voiceId: voiceId, speed: voiceSpeed)
    }
}
