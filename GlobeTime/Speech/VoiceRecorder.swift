import AVFoundation
import Observation

/// Records a grown-up reading the voice script, for cloning into a family voice.
/// The file lives in the temporary folder and is deleted once the voice is made.
@MainActor
@Observable
final class VoiceRecorder {
    enum State: Equatable {
        case idle
        case recording
        case recorded(URL)
        case micDenied
        case failed(String)
    }

    /// Chatterbox needs at least ~10 s to clone a steady voice; ~30 s captures more of it.
    static let minimumSeconds = 10.0
    static let targetSeconds = 30.0
    static let maximumSeconds = 45.0

    private(set) var state: State = .idle
    private(set) var elapsed: Double = 0
    /// Input loudness from 0 (silent) to 1, for the level meter.
    private(set) var level: Double = 0
    private(set) var isPlayingBack = false

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var meter: Task<Void, Never>?

    var recordedURL: URL? {
        if case .recorded(let url) = state { return url }
        return nil
    }

    var isLongEnough: Bool { elapsed >= Self.minimumSeconds }

    func start() async {
        discard()
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .micDenied
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: SpeechAudio.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
        ]
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = true
            guard recorder.record() else { throw RecorderError.couldNotStart }
            self.recorder = recorder
            elapsed = 0
            state = .recording
            startMeter()
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func stop() {
        guard let recorder, state == .recording else { return }
        elapsed = recorder.currentTime
        recorder.stop()
        meter?.cancel()
        level = 0
        self.recorder = nil
        state = .recorded(recorder.url)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func togglePlayback() {
        if isPlayingBack {
            player?.stop()
            isPlayingBack = false
            return
        }
        guard let url = recordedURL else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.play()
            self.player = player
            isPlayingBack = true
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(player.duration))
                self?.isPlayingBack = false
            }
        } catch {
            isPlayingBack = false
        }
    }

    /// Stops everything and deletes the recording.
    func discard() {
        recorder?.stop()
        recorder?.deleteRecording()
        recorder = nil
        player?.stop()
        player = nil
        isPlayingBack = false
        meter?.cancel()
        level = 0
        if let url = recordedURL { try? FileManager.default.removeItem(at: url) }
        elapsed = 0
        state = .idle
    }

    private func startMeter() {
        meter = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, let recorder = self.recorder else { return }
                recorder.updateMeters()
                self.elapsed = recorder.currentTime
                // -50 dB and below reads as silence.
                self.level = max(0, min(1, (Double(recorder.averagePower(forChannel: 0)) + 50) / 50))
                if self.elapsed >= Self.maximumSeconds { self.stop() }
            }
        }
    }

    private enum RecorderError: LocalizedError {
        case couldNotStart
        var errorDescription: String? { "The microphone could not start recording." }
    }
}
