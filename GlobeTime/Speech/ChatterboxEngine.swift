import ChatterboxCoreML
import Foundation
import os
import OSLog
import PerthCoreML

/// Turns one sentence into 24 kHz mono samples, and a reading into a voice.
protocol SpeechSynthesizing: Sendable {
    /// Loads the models. Safe to call more than once; later calls wait for the first.
    func prepare() async throws
    /// `voice` is a `*-conds.safetensors` file, or nil for the built-in narrator.
    func synthesize(_ text: String, voice: URL?, tone: VoiceTone) async throws -> [Float]
    /// Clones the speaker in `recording` into a conditioning file at `output`.
    func cloneVoice(from recording: URL, to output: URL) async throws
}

enum SpeechAudio {
    static let sampleRate = 24_000.0
}

/// Chatterbox Nano (Resemble AI, MIT) running fully on device through Core ML, via the
/// `ChatterboxCoreML` package. Nothing is downloaded: the models ship in the app bundle.
actor ChatterboxEngine: SpeechSynthesizing {
    enum EngineError: LocalizedError {
        case modelsMissing
        case simulator
        case notEnoughMemory

        var errorDescription: String? {
            switch self {
            case .modelsMissing: return "The voice files are missing from this build. Run `make voice-models` and rebuild."
            case .simulator: return "The voice runs on a real iPhone or iPad only; the iOS simulator cannot run its model."
            case .notEnoughMemory: return "There isn't enough free memory to load the natural voice right now."
            }
        }
    }

    /// Bundled folder name, created by Scripts/fetch_voice_models.py.
    static let bundleFolder = "ChatterboxNano"
    private static let log = Logger(subsystem: "com.globetime.app", category: "voice")

    private let modelDirectory: URL?
    private var model: ChatterboxCoreMLModel?
    private var loading: Task<ChatterboxCoreMLModel, Error>?

    init(modelDirectory: URL? = Bundle.main.url(forResource: ChatterboxEngine.bundleFolder, withExtension: nil)) {
        self.modelDirectory = modelDirectory
    }

    func prepare() async throws {
        _ = try await loadedModel()
    }

    func synthesize(_ text: String, voice: URL?, tone: VoiceTone) async throws -> [Float] {
        let model = try await loadedModel()
        // Sentence pauses are added by the speaker, which splits sentences itself so it
        // knows which words each piece of audio holds.
        let options = GenerationOptions(temperature: tone.temperature, commaPause: tone.commaPause)
        var samples: [Float] = []
        for try await chunk in model.generateStream(text, voice: voice, options: options) {
            samples.append(contentsOf: chunk.samples)
        }
        return samples
    }

    func cloneVoice(from recording: URL, to output: URL) async throws {
        guard let modelDirectory else { throw EngineError.modelsMissing }
        // The five cloning models are loaded only for this, then released.
        let cloner = try await VoiceCloner(modelDirectory: modelDirectory)
        try cloner.cloneVoice(from: recording, to: output)
    }

    private func loadedModel() async throws -> ChatterboxCoreMLModel {
        if let model { return model }
        if let loading { return try await loading.value }
        #if targetEnvironment(simulator)
        // The simulator's Core ML cannot load Chatterbox's multifunction, stateful T3 model.
        throw EngineError.simulator
        #else
        guard let directory = modelDirectory else { throw EngineError.modelsMissing }
        // iOS closes apps that outgrow their memory limit, which would end a story mid-sentence.
        let headroom = UInt64(os_proc_available_memory())
        if headroom > 0, headroom < VoiceCapability.minimumHeadroom { throw EngineError.notEnoughMemory }
        let task = Task { try await ChatterboxEngine.load(from: directory) }
        loading = task
        do {
            let loaded = try await task.value
            model = loaded
            loading = nil
            return loaded
        } catch {
            loading = nil
            throw error
        }
        #endif
    }

    private static func load(from directory: URL) async throws -> ChatterboxCoreMLModel {
        let start = Date()
        // Every utterance carries Resemble AI's inaudible Perth watermark, as upstream
        // Chatterbox does, so speech made from a family member's voice stays identifiable
        // as synthetic. Loaded from the bundle only; a failure costs the mark, not the voice.
        let watermark: AudioWatermarking
        do {
            watermark = PerthWatermark(watermarker: try PerthWatermarker(modelDirectory: directory))
        } catch {
            log.error("watermark unavailable: \(error.localizedDescription, privacy: .public)")
            watermark = NoWatermark()
        }
        let model = try await ChatterboxCoreMLModel.load(from: directory, watermarker: watermark)
        log.notice("voice ready in \(Date().timeIntervalSince(start), format: .fixed(precision: 1), privacy: .public)s")
        return model
    }
}
