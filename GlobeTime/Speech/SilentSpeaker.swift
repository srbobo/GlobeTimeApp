import Foundation

/// A speaker that makes no sound. Used by unit tests and UI tests; it still
/// reports word progress so captions can be exercised.
@MainActor
final class SilentSpeaker: SpeechSpeaking {
    private(set) var isSpeaking = false
    private(set) var spokenTexts: [String] = []
    private(set) var lastSettings: VoiceSettings?
    var onProgress: ((SpeechProgress) -> Void)?
    var onFinish: (() -> Void)?

    /// When true, `speak` immediately reports every word and finishes.
    var finishesImmediately: Bool

    init(finishesImmediately: Bool = true) {
        self.finishesImmediately = finishesImmediately
    }

    func speak(_ text: String, settings: VoiceSettings) {
        spokenTexts.append(text)
        lastSettings = settings
        isSpeaking = true
        guard finishesImmediately else { return }
        for range in CaptionHighlighter.wordRanges(in: text) {
            onProgress?(SpeechProgress(text: text, range: range))
        }
        finish()
    }

    func finish() {
        guard isSpeaking else { return }
        isSpeaking = false
        onFinish?()
    }

    func stop() {
        isSpeaking = false
    }
}
