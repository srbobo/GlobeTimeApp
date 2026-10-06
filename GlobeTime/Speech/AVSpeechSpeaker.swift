import AVFoundation
import Foundation

/// Reads text aloud with Apple's on-device neural text-to-speech voices and
/// reports word-by-word progress for karaoke-style captions.
@MainActor
final class AVSpeechSpeaker: NSObject, SpeechSpeaking, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking = false
    var onProgress: ((SpeechProgress) -> Void)?
    var onFinish: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    private func configureAudioSession() {
        do {
            // Playback category: speech is heard even with the ringer switch on silent.
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Speech still works without a configured session; only mixing behavior differs.
        }
    }

    static func installedVoices() -> [VoiceDescriptor] {
        AVSpeechSynthesisVoice.speechVoices().map { voice in
            let rank: Int
            switch voice.quality {
            case .premium: rank = 2
            case .enhanced: rank = 1
            default: rank = 0
            }
            let novelty = voice.voiceTraits.contains(.isNoveltyVoice) || voice.voiceTraits.contains(.isPersonalVoice)
            return VoiceDescriptor(identifier: voice.identifier, name: voice.name, language: voice.language,
                                   qualityRank: rank, isNovelty: novelty)
        }
    }

    func speak(_ text: String, settings: VoiceSettings) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = Float(min(VoiceSettings.maximumRate, max(VoiceSettings.minimumRate, settings.rate)))
        utterance.pitchMultiplier = Float(settings.pitch)
        utterance.prefersAssistiveTechnologySettings = false
        let voices = AVSpeechSpeaker.installedVoices()
        if let chosen = VoiceSelector.bestVoice(from: voices, preferredIdentifier: settings.voiceIdentifier) {
            utterance.voice = AVSpeechSynthesisVoice(identifier: chosen.identifier)
        }
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
    }

    // MARK: AVSpeechSynthesizerDelegate (called on an arbitrary thread; hop to the main actor)

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
                                       utterance: AVSpeechUtterance) {
        let text = utterance.speechString
        Task { @MainActor in
            self.onProgress?(SpeechProgress(text: text, range: characterRange))
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.onFinish?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
        }
    }
}
