import Foundation

/// Voice preferences applied to every utterance.
struct VoiceSettings: Equatable, Sendable {
    /// `AVSpeechSynthesisVoice.identifier`; nil picks the best available voice.
    var voiceIdentifier: String?
    /// 0...1 as used by AVSpeechUtterance (0.5 is the system default).
    var rate: Double
    var pitch: Double

    static let `default` = VoiceSettings(voiceIdentifier: nil, rate: 0.47, pitch: 1.0)
    static let minimumRate = 0.3
    static let maximumRate = 0.65
}

/// Which part of the current utterance is being spoken, as UTF-16 offsets.
struct SpeechProgress: Equatable, Sendable {
    let text: String
    let range: NSRange
}

/// Anything that can read a fact aloud. Implemented by Apple's speech synthesizer
/// in the app and by a silent stand-in during tests.
@MainActor
protocol SpeechSpeaking: AnyObject {
    var isSpeaking: Bool { get }
    var onProgress: ((SpeechProgress) -> Void)? { get set }
    var onFinish: (() -> Void)? { get set }
    func speak(_ text: String, settings: VoiceSettings)
    func stop()
}
