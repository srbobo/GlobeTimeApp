import Foundation

/// Voice preferences applied to every utterance.
struct VoiceSettings: Equatable, Sendable {
    /// A `VoiceChoice.id`: a built-in narrator tone or a recorded family voice.
    var voiceId: String
    /// Playback speed multiplier; 1.0 is the voice's natural pace.
    var speed: Double

    static let `default` = VoiceSettings(voiceId: VoiceCatalog.defaultVoiceId, speed: 1.0)
    static let minimumSpeed = 0.8
    static let maximumSpeed = 1.2

    var clampedSpeed: Double { min(VoiceSettings.maximumSpeed, max(VoiceSettings.minimumSpeed, speed)) }
}

/// Which part of the current utterance is being spoken, as UTF-16 offsets.
struct SpeechProgress: Equatable, Sendable {
    let text: String
    let range: NSRange
}

/// Whether the voice model is ready to speak.
enum VoiceEngineStatus: Equatable, Sendable {
    case idle
    case loading
    case ready
    case failed(String)
}

/// Anything that can read a fact aloud. Implemented by the on-device Chatterbox
/// voice in the app and by a silent stand-in during tests.
@MainActor
protocol SpeechSpeaking: AnyObject {
    var isSpeaking: Bool { get }
    var onProgress: ((SpeechProgress) -> Void)? { get set }
    var onFinish: (() -> Void)? { get set }
    func speak(_ text: String, settings: VoiceSettings)
    func stop()
}
