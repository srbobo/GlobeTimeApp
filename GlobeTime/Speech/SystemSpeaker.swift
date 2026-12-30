import AVFoundation
import Foundation

/// Reads facts with Apple's built-in text-to-speech on devices that cannot run the natural
/// AI voice. Each sentence is its own utterance so narrator tones keep their pauses, and
/// Apple's word callbacks drive the captions directly.
@MainActor
final class SystemSpeaker: NSObject, SpeechSpeaking, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking = false
    var onProgress: ((SpeechProgress) -> Void)?
    var onFinish: (() -> Void)?

    /// The text being read, and where each queued sentence starts in it.
    private var text = ""
    private var offsets: [ObjectIdentifier: Int] = [:]
    private var last: ObjectIdentifier?
    private let language: AppLanguage
    private lazy var voice: AVSpeechSynthesisVoice? = SystemSpeaker.bestVoice(for: language)

    init(language: AppLanguage = .current) {
        self.language = language
        super.init()
        synthesizer.delegate = self
    }

    /// Apple's default rate at 1.0x; reading speed and tone pace scale it.
    static func rate(speed: Double, tone: VoiceTone) -> Float {
        let rate = Double(AVSpeechUtteranceDefaultSpeechRate) * speed * tone.pace
        return Float(min(Double(AVSpeechUtteranceMaximumSpeechRate), max(Double(AVSpeechUtteranceMinimumSpeechRate), rate)))
    }

    static func installedVoices() -> [SystemVoiceDescriptor] {
        AVSpeechSynthesisVoice.speechVoices().map { voice in
            let rank: Int
            switch voice.quality {
            case .premium: rank = 2
            case .enhanced: rank = 1
            default: rank = 0
            }
            let novelty = voice.voiceTraits.contains(.isNoveltyVoice) || voice.voiceTraits.contains(.isPersonalVoice)
            return SystemVoiceDescriptor(identifier: voice.identifier, name: voice.name, language: voice.language,
                                         qualityRank: rank, isNovelty: novelty)
        }
    }

    static func bestVoice(for language: AppLanguage = .english) -> AVSpeechSynthesisVoice? {
        guard let best = SystemVoiceSelector.best(from: installedVoices(), language: language) else {
            return AVSpeechSynthesisVoice(language: language.speechLanguage)
        }
        return AVSpeechSynthesisVoice(identifier: best.identifier)
    }

    func speak(_ text: String, settings: VoiceSettings) {
        stop()
        // Family voices need the natural voice; Apple's voice reads them as the narrator.
        let tone = VoiceCatalog.narrators.first { $0.id == settings.voiceId }?.tone ?? .storyteller
        startAudioSession()
        self.text = text
        offsets = [:]
        let segments = SpeechTimeline.sentences(in: text)
        for (index, segment) in segments.enumerated() {
            let utterance = AVSpeechUtterance(string: segment.text)
            utterance.voice = voice
            utterance.rate = Self.rate(speed: settings.clampedSpeed, tone: tone)
            utterance.pitchMultiplier = tone.systemPitch
            utterance.postUtteranceDelay = index == segments.count - 1 ? 0 : tone.sentencePause
            utterance.prefersAssistiveTechnologySettings = false
            offsets[ObjectIdentifier(utterance)] = segment.range.location
            last = ObjectIdentifier(utterance)
            synthesizer.speak(utterance)
        }
        isSpeaking = !segments.isEmpty
        if segments.isEmpty { onFinish?() }
    }

    func stop() {
        offsets = [:]
        last = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
    }

    private func startAudioSession() {
        do {
            // Playback: heard even with the ringer switch on silent, like the natural voice.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Speech still plays without a configured session; only mixing differs.
        }
    }

    private func reportWord(_ range: NSRange, in utterance: ObjectIdentifier) {
        guard let offset = offsets[utterance] else { return }
        onProgress?(SpeechProgress(text: text, range: NSRange(location: offset + range.location, length: range.length)))
    }

    private func finished(_ utterance: ObjectIdentifier) {
        guard utterance == last, isSpeaking else { return }
        isSpeaking = false
        offsets = [:]
        last = nil
        onFinish?()
    }

    // MARK: AVSpeechSynthesizerDelegate (called off the main actor; hop back)

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
                                       utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.reportWord(characterRange, in: id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }
}
