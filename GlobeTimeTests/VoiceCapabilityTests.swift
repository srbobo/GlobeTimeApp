import XCTest
@testable import GlobeTime

final class VoiceCapabilityTests: XCTestCase {
    private let gib: UInt64 = 1_073_741_824

    private func device(gigabytes: Double, simulator: Bool = false, models: Bool = true) -> VoiceDeviceProfile {
        VoiceDeviceProfile(physicalMemory: UInt64(gigabytes * Double(gib)), isSimulator: simulator, hasVoiceModels: models)
    }

    // MARK: - Hardware

    func testSixGigabyteAndLargerDevicesCanRunTheNaturalVoice() {
        // A "6 GB" device reports a little under 6 GiB; M-series iPads report 8 or 16.
        for memory in [5.6, 6, 8, 16] {
            XCTAssertNil(VoiceCapability.hardwareLimitation(for: device(gigabytes: memory)), "\(memory) GB")
        }
    }

    func testSmallMemoryDevicesUseAppleVoice() {
        // iPad (9th and 10th generation), iPad mini 6, iPhone 12 and 13 report 3 to 4 GB.
        XCTAssertEqual(VoiceCapability.hardwareLimitation(for: device(gigabytes: 3.7)), .notEnoughMemory(gigabytes: 4))
        XCTAssertEqual(VoiceCapability.hardwareLimitation(for: device(gigabytes: 2.8)), .notEnoughMemory(gigabytes: 3))
    }

    func testSimulatorAndMissingModelsAreLimits() {
        XCTAssertEqual(VoiceCapability.hardwareLimitation(for: device(gigabytes: 16, simulator: true)), .simulator)
        XCTAssertEqual(VoiceCapability.hardwareLimitation(for: device(gigabytes: 8, models: false)), .missingModels)
        XCTAssertEqual(VoiceCapability.hardwareLimitation(for: device(gigabytes: 4, models: false)),
                       .notEnoughMemory(gigabytes: 4), "memory is the reason that matters on a real device")
    }

    func testGigabytesRoundUpToTheMarketedSize() {
        XCTAssertEqual(VoiceCapability.gigabytes(3_900_000_000), 4)
        XCTAssertEqual(VoiceCapability.gigabytes(8 * gib), 8)
    }

    func testCurrentProfileFindsTheBundledModels() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertFalse(VoiceDeviceProfile.current(modelDirectory: folder).hasVoiceModels)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("T3LM.mlmodelc"), withIntermediateDirectories: true)
        let profile = VoiceDeviceProfile.current(modelDirectory: folder)
        XCTAssertTrue(profile.hasVoiceModels)
        XCTAssertTrue(profile.isSimulator, "tests run in the simulator")
        XCTAssertGreaterThan(profile.physicalMemory, 0)
        XCTAssertFalse(VoiceDeviceProfile.current(modelDirectory: nil).hasVoiceModels)
    }

    // MARK: - Plan

    func testHardwareLimitsWinOverEveryPreference() {
        for preference in VoiceEnginePreference.allCases {
            let plan = VoiceCapability.plan(preference: preference, hardware: .notEnoughMemory(gigabytes: 4),
                                            measuredTooSlow: false, loadFailure: nil)
            XCTAssertEqual(plan, VoicePlan(engine: .system, limitation: .notEnoughMemory(gigabytes: 4)))
        }
    }

    func testAutomaticUsesTheNaturalVoiceUntilItMeasuresTooSlow() {
        XCTAssertEqual(VoiceCapability.plan(preference: .automatic, hardware: nil, measuredTooSlow: false, loadFailure: nil),
                       VoicePlan(engine: .natural, limitation: nil))
        XCTAssertEqual(VoiceCapability.plan(preference: .automatic, hardware: nil, measuredTooSlow: true, loadFailure: nil),
                       VoicePlan(engine: .system, limitation: .tooSlow))
    }

    func testChoosingNaturalKeepsItEvenWhenSlow() {
        XCTAssertEqual(VoiceCapability.plan(preference: .natural, hardware: nil, measuredTooSlow: true, loadFailure: nil),
                       VoicePlan(engine: .natural, limitation: nil))
    }

    func testChoosingAppleVoiceNeedsNoExplanation() {
        XCTAssertEqual(VoiceCapability.plan(preference: .system, hardware: nil, measuredTooSlow: true, loadFailure: "x"),
                       VoicePlan(engine: .system, limitation: nil))
    }

    func testAFailedLoadFallsBackToAppleVoice() {
        for preference in [VoiceEnginePreference.automatic, .natural] {
            XCTAssertEqual(VoiceCapability.plan(preference: preference, hardware: nil, measuredTooSlow: false, loadFailure: "No room."),
                           VoicePlan(engine: .system, limitation: .failedToLoad("No room.")))
        }
    }

    func testExplanationsNameTheDevice() {
        let memory = VoiceLimitation.notEnoughMemory(gigabytes: 4).explanation(device: "iPad")
        XCTAssertTrue(memory.contains("iPad"))
        XCTAssertTrue(memory.contains("4 GB"))
        XCTAssertTrue(memory.contains("6 GB"))
        XCTAssertTrue(VoiceLimitation.tooSlow.explanation(device: "iPhone").contains("iPhone"))
        XCTAssertTrue(VoiceLimitation.failedToLoad("Oops.").explanation(device: "iPad").hasPrefix("Oops."))
        for limitation in [VoiceLimitation.simulator, .missingModels, .notEnoughMemory(gigabytes: 3), .tooSlow, .failedToLoad("x")] {
            XCTAssertTrue(limitation.explanation(device: "iPad").contains("Apple's voice"))
        }
    }

    func testOnlyHardwareLimitsArePermanent() {
        XCTAssertTrue(VoiceLimitation.simulator.isPermanent)
        XCTAssertTrue(VoiceLimitation.missingModels.isPermanent)
        XCTAssertTrue(VoiceLimitation.notEnoughMemory(gigabytes: 4).isPermanent)
        XCTAssertFalse(VoiceLimitation.tooSlow.isPermanent)
        XCTAssertFalse(VoiceLimitation.failedToLoad("x").isPermanent)
    }

    // MARK: - Speed

    func testWarmUpSentenceIsNotCounted() {
        var monitor = VoiceSpeedMonitor()
        monitor.record(audioSeconds: 2, workSeconds: 20)
        XCTAssertEqual(monitor.sentences, 0)
        XCTAssertNil(monitor.realTimeFactor)
    }

    func testUndecidedUntilEnoughSentences() {
        var monitor = VoiceSpeedMonitor()
        monitor.record(audioSeconds: 2, workSeconds: 1)
        for _ in 1..<VoiceSpeedMonitor.sentencesNeeded {
            monitor.record(audioSeconds: 2, workSeconds: 10)
        }
        XCTAssertEqual(monitor.verdict, .undecided)
        monitor.record(audioSeconds: 2, workSeconds: 10)
        XCTAssertEqual(monitor.verdict, .tooSlow)
    }

    func testFastDevicesPass() {
        var monitor = VoiceSpeedMonitor()
        for _ in 0...VoiceSpeedMonitor.sentencesNeeded {
            monitor.record(audioSeconds: 3, workSeconds: 2.5)
        }
        XCTAssertEqual(monitor.realTimeFactor ?? 0, 1.2, accuracy: 0.0001)
        XCTAssertEqual(monitor.verdict, .fastEnough)
    }

    func testJustUnderRealTimeIsStillFastEnough() {
        var monitor = VoiceSpeedMonitor()
        for _ in 0...VoiceSpeedMonitor.sentencesNeeded {
            monitor.record(audioSeconds: 2, workSeconds: 2.4)
        }
        XCTAssertEqual(monitor.verdict, .fastEnough, "about 0.83x real time leaves only short gaps")
    }

    func testEmptyMeasurementsAreIgnored() {
        var monitor = VoiceSpeedMonitor()
        monitor.record(audioSeconds: 0, workSeconds: 1)
        monitor.record(audioSeconds: 1, workSeconds: 0)
        XCTAssertEqual(monitor, VoiceSpeedMonitor())
    }
}

final class SystemVoiceSelectorTests: XCTestCase {
    private let voices = [
        SystemVoiceDescriptor(identifier: "fred", name: "Fred", language: "en-US", qualityRank: 0, isNovelty: false),
        SystemVoiceDescriptor(identifier: "samantha", name: "Samantha", language: "en-US", qualityRank: 0, isNovelty: false),
        SystemVoiceDescriptor(identifier: "zoe", name: "Zoe", language: "en-US", qualityRank: 2, isNovelty: false),
        SystemVoiceDescriptor(identifier: "daniel", name: "Daniel", language: "en-GB", qualityRank: 2, isNovelty: false),
        SystemVoiceDescriptor(identifier: "bubbles", name: "Bubbles", language: "en-US", qualityRank: 2, isNovelty: true),
        SystemVoiceDescriptor(identifier: "amelie", name: "Amélie", language: "fr-CA", qualityRank: 2, isNovelty: false),
    ]

    func testPrefersPremiumNaturalUSEnglish() {
        XCTAssertEqual(SystemVoiceSelector.best(from: voices)?.identifier, "zoe")
    }

    func testRankingOrderSkipsOtherLanguages() {
        XCTAssertEqual(SystemVoiceSelector.ranked(voices).map(\.identifier), ["zoe", "daniel", "samantha", "bubbles", "fred"])
    }

    func testNoEnglishVoiceMeansNoPick() {
        let french = [SystemVoiceDescriptor(identifier: "a", name: "A", language: "fr-FR", qualityRank: 0, isNovelty: false)]
        XCTAssertNil(SystemVoiceSelector.best(from: french))
    }

    @MainActor
    func testTonesKeepTheirPaceThroughAppleVoice() {
        let bedtime = SystemSpeaker.rate(speed: 1, tone: .bedtime)
        let storyteller = SystemSpeaker.rate(speed: 1, tone: .storyteller)
        let adventure = SystemSpeaker.rate(speed: 1, tone: .adventure)
        XCTAssertLessThan(bedtime, storyteller)
        XCTAssertLessThan(storyteller, adventure)
        XCTAssertLessThan(VoiceTone.bedtime.systemPitch, VoiceTone.adventure.systemPitch)
        XCTAssertLessThanOrEqual(SystemSpeaker.rate(speed: 50, tone: .adventure), 1)
    }
}
