import AVFoundation
import OSLog

/// Plays an utterance's audio as its sentences arrive, and reports how far it has got.
@MainActor
protocol SpeechAudioOutput: AnyObject {
    /// Starts a new utterance at `rate` times normal speed (pitch is kept).
    func begin(rate: Double)
    /// Queues 24 kHz mono samples after everything already queued.
    func enqueue(_ samples: [Float])
    /// Samples of the utterance played so far (not counting waits for audio to arrive).
    var playedSamples: Int { get }
    /// True when every queued sample has been played.
    var isDrained: Bool { get }
    /// Called each time the queue runs dry.
    var onDrained: (() -> Void)? { get set }
    func stop()
}

/// `AVAudioEngine` player with a time-pitch unit, so the reading-speed setting changes
/// pace without making the voice squeaky or deep.
@MainActor
final class SpeechAudioPlayer: SpeechAudioOutput {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let format: AVAudioFormat?
    private static let log = Logger(subsystem: "com.globetime.app", category: "voice")

    /// Samples of the utterance scheduled so far.
    private var enqueuedSamples = 0
    /// Player samples that passed while nothing was queued; subtracted so captions
    /// track the speech, not the wall clock.
    private var idleSamples = 0
    private var pendingBuffers = 0
    /// Bumped by `begin`/`stop` so completions from an earlier utterance are ignored.
    private var generation = 0
    var onDrained: (() -> Void)?

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: SpeechAudio.sampleRate, channels: 1)
        engine.attach(player)
        engine.attach(timePitch)
        engine.connect(player, to: timePitch, format: format)
        engine.connect(timePitch, to: engine.mainMixerNode, format: format)
        observeInterruptions()
    }

    var isDrained: Bool { pendingBuffers == 0 }

    var playedSamples: Int {
        min(enqueuedSamples, max(0, playerSample - idleSamples))
    }

    func begin(rate: Double) {
        resetPlayback()
        timePitch.rate = Float(rate)
        do {
            let session = AVAudioSession.sharedInstance()
            // Playback: heard even with the ringer switch on silent.
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            if !engine.isRunning { try engine.start() }
            player.play()
        } catch {
            Self.log.error("audio start failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func enqueue(_ samples: [Float]) {
        guard let format, !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            if let base = source.baseAddress { channel.update(from: base, count: samples.count) }
        }
        // If the queue ran dry while this sentence was being made, the player kept
        // counting; skip that gap so the new audio lines up with its words.
        if pendingBuffers == 0 {
            idleSamples = max(idleSamples, playerSample - enqueuedSamples)
        }
        enqueuedSamples += samples.count
        pendingBuffers += 1
        let current = generation
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { @Sendable [weak self] _ in
            Task { @MainActor in self?.bufferFinished(generation: current) }
        }
    }

    /// Ends the utterance and lets music the family was playing come back up.
    func stop() {
        resetPlayback()
        guard engine.isRunning else { return }
        engine.pause()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private var playerSample: Int {
        guard let nodeTime = player.lastRenderTime, nodeTime.isSampleTimeValid,
              let time = player.playerTime(forNodeTime: nodeTime) else { return 0 }
        return max(0, Int(time.sampleTime))
    }

    private func resetPlayback() {
        generation += 1
        player.stop()
        enqueuedSamples = 0
        idleSamples = 0
        pendingBuffers = 0
    }

    private func bufferFinished(generation finished: Int) {
        guard finished == generation else { return }
        pendingBuffers = max(0, pendingBuffers - 1)
        if pendingBuffers == 0 { onDrained?() }
    }

    private func observeInterruptions() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let rawType = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                // A call or alarm paused the engine mid-fact; pick up where it left off.
                guard rawType == AVAudioSession.InterruptionType.ended.rawValue else { return }
                self?.resumeIfNeeded()
            }
        }
        // Plugging in headphones stops the engine; without a restart the fact would never finish.
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resumeIfNeeded() }
        }
    }

    private func resumeIfNeeded() {
        guard pendingBuffers > 0 else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
        player.play()
    }
}
