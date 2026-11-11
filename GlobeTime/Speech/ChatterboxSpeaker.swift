import Foundation
import Observation
import OSLog

/// Reads facts aloud with Chatterbox. Each sentence is generated (or pulled from the
/// cache) and queued while the one before it plays, so speech starts after the first
/// sentence is ready instead of the whole fact. Captions follow estimated word timings.
@MainActor
@Observable
final class ChatterboxSpeaker: SpeechSpeaking {
    /// What a `VoiceSettings.voiceId` means right now.
    struct ResolvedVoice: Equatable, Sendable {
        /// Conditioning file for a family voice; nil for the built-in narrator.
        let conds: URL?
        /// Filename-safe key that groups this voice's cached audio.
        let cacheKey: String
        let tone: VoiceTone
    }

    private(set) var isSpeaking = false
    private(set) var status: VoiceEngineStatus = .idle

    @ObservationIgnored var onProgress: ((SpeechProgress) -> Void)?
    @ObservationIgnored var onFinish: (() -> Void)?
    /// Called after each newly made sentence with its length and how long it took, both in seconds.
    @ObservationIgnored var onSynthesized: ((_ audioSeconds: Double, _ workSeconds: Double) -> Void)?

    @ObservationIgnored private let synthesizer: SpeechSynthesizing
    @ObservationIgnored private let output: SpeechAudioOutput
    @ObservationIgnored private let cache: SpeechAudioCache?
    @ObservationIgnored private let resolveVoice: (String) -> ResolvedVoice
    @ObservationIgnored private let tickInterval: Duration

    @ObservationIgnored private var utterance = 0
    @ObservationIgnored private var text = ""
    @ObservationIgnored private var timings: [WordTiming] = []
    @ObservationIgnored private var lastRange: NSRange?
    @ObservationIgnored private var synthesisDone = false
    @ObservationIgnored private var production: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    private static let log = Logger(subsystem: "com.globetime.app", category: "voice")

    init(synthesizer: SpeechSynthesizing, output: SpeechAudioOutput, cache: SpeechAudioCache?,
         tickInterval: Duration = .milliseconds(40), resolveVoice: @escaping (String) -> ResolvedVoice) {
        self.synthesizer = synthesizer
        self.output = output
        self.cache = cache
        self.tickInterval = tickInterval
        self.resolveVoice = resolveVoice
    }

    /// Loads the voice in the background (the first launch compiles it for the Neural Engine).
    func prepare() async {
        switch status {
        case .loading, .ready: return
        case .idle, .failed: status = .loading
        }
        do {
            try await synthesizer.prepare()
            status = .ready
        } catch {
            Self.log.error("voice failed to load: \(error.localizedDescription, privacy: .public)")
            status = .failed(error.localizedDescription)
        }
    }

    func speak(_ text: String, settings: VoiceSettings) {
        stop()
        utterance += 1
        let id = utterance
        let voice = resolveVoice(settings.voiceId)
        self.text = text
        timings = []
        lastRange = nil
        synthesisDone = false
        isSpeaking = true
        output.onDrained = { [weak self] in self?.finishIfDone(id) }
        output.begin(rate: settings.clampedSpeed * voice.tone.pace)
        production = Task { [weak self] in await self?.produce(text, voice: voice, id: id) }
        startTicker(id)
    }

    func stop() {
        utterance += 1
        production?.cancel()
        ticker?.cancel()
        production = nil
        ticker = nil
        if isSpeaking {
            isSpeaking = false
            output.stop()
        }
    }

    func cloneVoice(from recording: URL, to output: URL) async throws {
        try await synthesizer.cloneVoice(from: recording, to: output)
    }

    /// Deletes the cached audio spoken in one voice (when that family voice is deleted).
    func forgetAudio(cacheKey: String) {
        guard let cache else { return }
        Task.detached(priority: .utility) { cache.removeAll(voiceKey: cacheKey) }
    }

    // MARK: - Producing audio

    private func produce(_ text: String, voice: ResolvedVoice, id: Int) async {
        var offset = 0
        for segment in SpeechTimeline.sentences(in: text) {
            let samples: [Float]
            do {
                samples = try await audio(for: segment.text, voice: voice)
            } catch {
                guard id == utterance else { return }
                Self.log.error("speech failed: \(error.localizedDescription, privacy: .public)")
                if offset == 0 { status = .failed(error.localizedDescription) }
                break
            }
            guard id == utterance, !Task.isCancelled else { return }
            if status != .ready { status = .ready }
            timings += SpeechTimeline.wordTimings(for: segment, in: text, samples: samples, offset: offset)
            let pause = [Float](repeating: 0, count: Int(voice.tone.sentencePause * SpeechAudio.sampleRate))
            output.enqueue(samples + pause)
            offset += samples.count + pause.count
        }
        guard id == utterance else { return }
        synthesisDone = true
        finishIfDone(id)
    }

    private func audio(for sentence: String, voice: ResolvedVoice) async throws -> [Float] {
        if let cache {
            let cached = await Task.detached(priority: .userInitiated) {
                cache.samples(text: sentence, voiceKey: voice.cacheKey, tone: voice.tone)
            }.value
            if let cached { return cached }
        }
        let clock = ContinuousClock()
        let started = clock.now
        let samples = try await synthesizer.synthesize(sentence, voice: voice.conds, tone: voice.tone)
        let work = started.duration(to: clock.now)
        onSynthesized?(Double(samples.count) / SpeechAudio.sampleRate,
                       Double(work.components.seconds) + Double(work.components.attoseconds) / 1e18)
        if let cache {
            Task.detached(priority: .utility) {
                cache.store(samples, text: sentence, voiceKey: voice.cacheKey, tone: voice.tone)
            }
        }
        return samples
    }

    // MARK: - Captions and finishing

    private func startTicker(_ id: Int) {
        let interval = tickInterval
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard let self, id == self.utterance else { return }
                self.reportProgress()
            }
        }
    }

    private func reportProgress() {
        guard let range = SpeechTimeline.word(at: output.playedSamples, in: timings), range != lastRange else { return }
        lastRange = range
        onProgress?(SpeechProgress(text: text, range: range))
    }

    private func finishIfDone(_ id: Int) {
        guard id == utterance, isSpeaking, synthesisDone, output.isDrained else { return }
        if let last = timings.last, last.range != lastRange {
            lastRange = last.range
            onProgress?(SpeechProgress(text: text, range: last.range))
        }
        ticker?.cancel()
        ticker = nil
        production = nil
        isSpeaking = false
        output.stop()
        onFinish?()
    }
}
