import XCTest
@testable import GlobeTime

@MainActor
final class VoiceRouterTests: XCTestCase {
    private var natural: SilentSpeaker!
    private var system: SilentSpeaker!
    private var engine = VoiceEngineKind.natural

    override func setUp() {
        natural = SilentSpeaker(finishesImmediately: false)
        system = SilentSpeaker(finishesImmediately: false)
        engine = .natural
    }

    private func makeRouter(withNatural: Bool = true) -> VoiceRouter {
        VoiceRouter(natural: withNatural ? natural : nil, system: system) { [unowned self] in self.engine }
    }

    func testEachFactGoesToTheEngineChosenAtThatMoment() {
        let router = makeRouter()
        router.speak("One.", settings: .default)
        XCTAssertEqual(natural.spokenTexts, ["One."])
        XCTAssertTrue(router.isSpeaking)

        engine = .system
        router.speak("Two.", settings: .default)
        XCTAssertEqual(system.spokenTexts, ["Two."])
        XCTAssertFalse(natural.isSpeaking, "the natural voice stops when Apple's takes over")
        XCTAssertTrue(router.isSpeaking)
    }

    func testWithoutTheNaturalVoiceEverythingGoesToAppleVoice() {
        let router = makeRouter(withNatural: false)
        router.speak("Hello.", settings: .default)
        XCTAssertEqual(system.spokenTexts, ["Hello."])
        XCTAssertTrue(router.selected === system)
    }

    func testOnlyTheCurrentSpeakerReportsProgressAndFinishing() {
        let router = makeRouter()
        var words: [String] = []
        var finishes = 0
        router.onProgress = { words.append(($0.text as NSString).substring(with: $0.range)) }
        router.onFinish = { finishes += 1 }

        router.speak("Hi there.", settings: .default)
        system.onProgress?(SpeechProgress(text: "Old", range: NSRange(location: 0, length: 3)))
        system.onFinish?()
        XCTAssertEqual(words, [])
        XCTAssertEqual(finishes, 0, "a speaker that is not reading is ignored")

        natural.onProgress?(SpeechProgress(text: "Hi there.", range: NSRange(location: 0, length: 2)))
        natural.finish()
        XCTAssertEqual(words, ["Hi"])
        XCTAssertEqual(finishes, 1)
        XCTAssertFalse(router.isSpeaking)
    }

    func testStopStopsTheCurrentSpeaker() {
        let router = makeRouter()
        router.stop()
        XCTAssertFalse(router.isSpeaking, "stopping before speaking is safe")
        router.speak("Hello.", settings: .default)
        router.stop()
        XCTAssertFalse(natural.isSpeaking)
        XCTAssertFalse(router.isSpeaking)
    }
}

@MainActor
final class AppModelVoiceTests: XCTestCase {
    private func makeModel(memory: Int? = nil) -> AppModel {
        var configuration = AppConfiguration()
        configuration.isUITesting = true
        configuration.simulatedMemoryGigabytes = memory
        return AppModel(configuration: configuration)
    }

    func testParsesSimulatedMemory() {
        XCTAssertEqual(AppConfiguration.parse(arguments: ["-voiceMemoryGB", "4"]).simulatedMemoryGigabytes, 4)
        XCTAssertNil(AppConfiguration.parse(arguments: ["-voiceMemoryGB", "lots"]).simulatedMemoryGigabytes)
        XCTAssertNil(AppConfiguration.parse(arguments: ["-voiceMemoryGB", "0"]).simulatedMemoryGigabytes)
        XCTAssertNil(AppConfiguration.parse(arguments: []).simulatedMemoryGigabytes)
    }

    func testSmallDevicesReadWithAppleVoiceAndCannotRecordFamilyVoices() {
        let model = makeModel(memory: 4)
        XCTAssertEqual(model.hardwareLimitation, .notEnoughMemory(gigabytes: 4))
        XCTAssertEqual(model.voicePlan, VoicePlan(engine: .system, limitation: .notEnoughMemory(gigabytes: 4)))
        XCTAssertFalse(model.canRecordFamilyVoices)
    }

    func testCapableDevicesUseTheNaturalVoice() {
        for model in [makeModel(), makeModel(memory: 8)] {
            XCTAssertNil(model.hardwareLimitation)
            XCTAssertEqual(model.voicePlan.engine, .natural)
            XCTAssertTrue(model.canRecordFamilyVoices)
        }
    }

    func testFamilyVoicesAreOfferedOnlyWhileTheNaturalVoiceReads() throws {
        let model = makeModel()
        let conds = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-conds.safetensors")
        try Data("conds".utf8).write(to: conds)
        defer { try? FileManager.default.removeItem(at: conds) }
        let grandpa = try XCTUnwrap(model.familyVoices.add(name: "Grandpa", condsFile: conds, recordingSeconds: 30))
        model.settings.voiceId = VoiceCatalog.familyChoice(for: grandpa).id
        XCTAssertEqual(model.voiceChoices.count, VoiceTone.allCases.count + 1)
        XCTAssertEqual(model.selectedVoiceChoice.name, "Grandpa")

        model.setVoiceEngine(.system)
        XCTAssertEqual(model.voiceChoices.count, VoiceTone.allCases.count)
        XCTAssertEqual(model.selectedVoiceChoice.id, VoiceCatalog.defaultVoiceId, "Apple's voice reads as the narrator")
        XCTAssertEqual(model.settings.voiceId, VoiceCatalog.familyChoice(for: grandpa).id, "the choice is kept for later")

        model.setVoiceEngine(.automatic)
        XCTAssertEqual(model.selectedVoiceChoice.name, "Grandpa")
    }

    func testASlowDeviceSwitchesToAppleVoiceUntilRetried() {
        let model = makeModel()
        for _ in 0...VoiceSpeedMonitor.sentencesNeeded {
            model.recordVoiceSpeed(audioSeconds: 2, workSeconds: 6)
        }
        XCTAssertTrue(model.settings.naturalVoiceTooSlow)
        XCTAssertEqual(model.voicePlan, VoicePlan(engine: .system, limitation: .tooSlow))

        model.setVoiceEngine(.natural)
        XCTAssertEqual(model.voicePlan.engine, .natural, "a grown-up can keep the natural voice anyway")

        model.setVoiceEngine(.automatic)
        model.retryNaturalVoice()
        XCTAssertFalse(model.settings.naturalVoiceTooSlow)
        XCTAssertEqual(model.voicePlan.engine, .natural)
    }

    func testAFastDeviceKeepsTheNaturalVoice() {
        let model = makeModel()
        for _ in 0...VoiceSpeedMonitor.sentencesNeeded {
            model.recordVoiceSpeed(audioSeconds: 2, workSeconds: 1)
        }
        XCTAssertFalse(model.settings.naturalVoiceTooSlow)
        XCTAssertEqual(model.voicePlan.engine, .natural)
    }
}
