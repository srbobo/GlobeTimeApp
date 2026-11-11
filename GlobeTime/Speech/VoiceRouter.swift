import Foundation

/// The speaker the game talks to. Each fact goes to the natural AI voice or to Apple's
/// voice, whichever `engine()` says this device should use right now.
@MainActor
final class VoiceRouter: SpeechSpeaking {
    private let natural: SpeechSpeaking?
    private let system: SpeechSpeaking
    private let engine: () -> VoiceEngineKind
    private var current: SpeechSpeaking?

    var onProgress: ((SpeechProgress) -> Void)?
    var onFinish: (() -> Void)?

    var isSpeaking: Bool { current?.isSpeaking ?? false }

    init(natural: SpeechSpeaking?, system: SpeechSpeaking, engine: @escaping () -> VoiceEngineKind) {
        self.natural = natural
        self.system = system
        self.engine = engine
        for speaker in [natural, system].compactMap({ $0 }) {
            speaker.onProgress = { [weak self, weak speaker] progress in
                guard let self, speaker === self.current else { return }
                self.onProgress?(progress)
            }
            speaker.onFinish = { [weak self, weak speaker] in
                guard let self, speaker === self.current else { return }
                self.onFinish?()
            }
        }
    }

    /// The speaker `speak` would use now.
    var selected: SpeechSpeaking {
        if engine() == .natural, let natural { return natural }
        return system
    }

    func speak(_ text: String, settings: VoiceSettings) {
        current?.stop()
        let speaker = selected
        current = speaker
        speaker.speak(text, settings: settings)
    }

    func stop() {
        current?.stop()
    }
}
