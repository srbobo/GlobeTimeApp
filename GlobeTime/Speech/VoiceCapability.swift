import Foundation
import UIKit

/// Which engine reads facts aloud.
enum VoiceEngineKind: String, Sendable {
    /// Chatterbox Nano, the on-device AI voice (narrator tones and family voices).
    case natural
    /// Apple's built-in text-to-speech, which runs on every iPhone and iPad.
    case system
}

/// The grown-up's choice in Settings › Voice.
enum VoiceEnginePreference: String, CaseIterable, Identifiable, Sendable {
    /// The natural voice when this device can keep up, otherwise Apple's voice.
    case automatic
    case natural
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return String(localized: "Automatic", comment: "Voice engine choice")
        case .natural: return String(localized: "Natural AI voice", comment: "Voice engine choice")
        case .system: return String(localized: "Apple voice", comment: "Voice engine choice")
        }
    }
}

/// Facts about this device that decide whether the on-device AI voice can run.
struct VoiceDeviceProfile: Equatable, Sendable {
    var physicalMemory: UInt64
    var isSimulator: Bool
    var hasVoiceModels: Bool

    static func current(modelDirectory: URL?) -> VoiceDeviceProfile {
        #if targetEnvironment(simulator)
        let isSimulator = true
        #else
        let isSimulator = false
        #endif
        let hasModels = modelDirectory.map { FileManager.default.fileExists(atPath: $0.appendingPathComponent("T3LM.mlmodelc").path) }
        return VoiceDeviceProfile(physicalMemory: ProcessInfo.processInfo.physicalMemory, isSimulator: isSimulator,
                                  hasVoiceModels: hasModels ?? false)
    }
}

/// Why facts are read with Apple's voice instead of the natural one.
enum VoiceLimitation: Equatable, Sendable {
    /// The iOS simulator's Core ML cannot load Chatterbox's stateful model.
    case simulator
    /// A developer build made without `make voice-models`.
    case missingModels
    /// Too little memory to hold the models next to the globe; `gigabytes` is this device's RAM.
    case notEnoughMemory(gigabytes: Int)
    /// The natural voice loaded but made speech slower than it plays, leaving long gaps.
    case tooSlow
    /// The natural voice failed to load.
    case failedToLoad(String)
    /// Low Power Mode is on; the natural voice comes back when it is turned off.
    case lowPowerMode
    /// iOS is slowing the device down to cool it; the natural voice comes back when it cools.
    case tooHot

    /// True for limits of the hardware or build, which no setting can lift.
    var isPermanent: Bool {
        switch self {
        case .simulator, .missingModels, .notEnoughMemory: return true
        case .tooSlow, .failedToLoad, .lowPowerMode, .tooHot: return false
        }
    }

    /// Whether "Try the natural voice again" can help (power and heat clear up on their own).
    var canRetry: Bool {
        switch self {
        case .tooSlow, .failedToLoad: return true
        case .simulator, .missingModels, .notEnoughMemory, .lowPowerMode, .tooHot: return false
        }
    }

    /// A sentence for grown-ups in Settings. `device` is "iPhone" or "iPad".
    func explanation(device: String) -> String {
        switch self {
        case .simulator:
            return "The simulator can't run the natural AI voice, so Apple's voice reads instead."
        case .missingModels:
            return "This build has no natural voice files (run `make voice-models`), so Apple's voice reads instead."
        case .notEnoughMemory(let gigabytes):
            return "The natural AI voice needs a \(device) with at least \(VoiceCapability.minimumMemoryGigabytes) GB of memory, "
                + "and this one has \(gigabytes) GB, so Apple's voice reads instead."
        case .tooSlow:
            return "The natural AI voice was too slow on this \(device) and left long pauses, so Apple's voice reads instead."
        case .failedToLoad(let message):
            return "\(message) Apple's voice reads instead."
        case .lowPowerMode:
            return "Low Power Mode is on, so Apple's voice reads to save battery. The natural AI voice returns when it's off."
        case .tooHot:
            return "This \(device) is warm, so Apple's voice reads while it cools down. The natural AI voice returns after."
        }
    }
}

/// What reads right now, and why the natural voice is not reading (if it isn't).
struct VoicePlan: Equatable, Sendable {
    let engine: VoiceEngineKind
    let limitation: VoiceLimitation?
}

/// Decides which voice a device can use. Chatterbox Nano keeps ~720 MB of Core ML models
/// in memory and generates speech on the Neural Engine; on the package's own iPhone 17 Pro Max
/// measurements it runs at roughly real time, so older chips fall behind and small-memory
/// devices risk being closed by iOS mid-story. Those devices read with Apple's voice.
enum VoiceCapability {
    /// iPhones and iPads with 6 GB or more (iPhone 12 Pro, 13 Pro, 14 and later; iPad with A16,
    /// iPad mini with A17 Pro, every M-series iPad). 4 GB devices report under 4 GiB.
    static let minimumMemoryGigabytes = 6
    static let minimumPhysicalMemory: UInt64 = 5 * 1_073_741_824

    /// Free memory iOS must still allow this app before the models load (checked on device).
    static let minimumHeadroom: UInt64 = 1_536 * 1_048_576

    /// The hardware or build limit that rules out the natural voice, if any.
    static func hardwareLimitation(for profile: VoiceDeviceProfile) -> VoiceLimitation? {
        if profile.isSimulator { return .simulator }
        if profile.physicalMemory < minimumPhysicalMemory {
            return .notEnoughMemory(gigabytes: gigabytes(profile.physicalMemory))
        }
        if !profile.hasVoiceModels { return .missingModels }
        return nil
    }

    /// Rounds reported memory to the marketed size (a "4 GB" device reports a little less).
    static func gigabytes(_ bytes: UInt64) -> Int {
        Int((Double(bytes) / 1_073_741_824).rounded(.up))
    }

    /// In Automatic, Low Power Mode and heat hand reading to Apple's lighter voice until they pass.
    /// Choosing "Natural AI voice" keeps it regardless.
    static func plan(preference: VoiceEnginePreference, hardware: VoiceLimitation?, measuredTooSlow: Bool,
                     loadFailure: String?, conditions: DeviceConditions = .normal) -> VoicePlan {
        if let hardware { return VoicePlan(engine: .system, limitation: hardware) }
        switch preference {
        case .system:
            return VoicePlan(engine: .system, limitation: nil)
        case .natural, .automatic:
            if let loadFailure { return VoicePlan(engine: .system, limitation: .failedToLoad(loadFailure)) }
            if preference == .automatic {
                if measuredTooSlow { return VoicePlan(engine: .system, limitation: .tooSlow) }
                if conditions.isLowPowerMode { return VoicePlan(engine: .system, limitation: .lowPowerMode) }
                if conditions.isHot { return VoicePlan(engine: .system, limitation: .tooHot) }
            }
            return VoicePlan(engine: .natural, limitation: nil)
        }
    }
}

/// Watches how fast the natural voice makes speech compared with how long that speech plays.
/// Sentences are made while the one before plays, so anything slower than real time leaves
/// silent gaps between sentences.
struct VoiceSpeedMonitor: Equatable, Sendable {
    enum Verdict: Equatable, Sendable { case undecided, fastEnough, tooSlow }

    /// The first sentence after loading includes Neural Engine warm-up, so it is not counted.
    static let warmUpSentences = 1
    static let sentencesNeeded = 3
    /// Seconds of speech per second of work below which the pauses get long.
    static let slowestRealTimeFactor = 0.75

    private(set) var ignored = 0
    private(set) var sentences = 0
    private(set) var audioSeconds = 0.0
    private(set) var workSeconds = 0.0

    var realTimeFactor: Double? {
        workSeconds > 0 ? audioSeconds / workSeconds : nil
    }

    var verdict: Verdict {
        guard sentences >= Self.sentencesNeeded, let factor = realTimeFactor else { return .undecided }
        return factor < Self.slowestRealTimeFactor ? .tooSlow : .fastEnough
    }

    mutating func record(audioSeconds audio: Double, workSeconds work: Double) {
        guard audio > 0, work > 0 else { return }
        if ignored < Self.warmUpSentences {
            ignored += 1
            return
        }
        sentences += 1
        audioSeconds += audio
        workSeconds += work
    }
}

/// "iPhone" or "iPad", for sentences about this device.
enum DeviceName {
    @MainActor static var current: String {
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    }
}
