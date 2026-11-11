import XCTest
@testable import GlobeTime

/// Records what the speaker asks for and returns `samplesPerSentence` of sound.
actor FakeSynthesizer: SpeechSynthesizing {
    private(set) var requests: [(text: String, voice: URL?, tone: VoiceTone)] = []
    private(set) var prepareCount = 0
    var failure: Error?
    let samplesPerSentence: Int

    init(samplesPerSentence: Int = 2_400, failure: Error? = nil) {
        self.samplesPerSentence = samplesPerSentence
        self.failure = failure
    }

    func prepare() async throws {
        prepareCount += 1
        if let failure { throw failure }
    }

    func synthesize(_ text: String, voice: URL?, tone: VoiceTone) async throws -> [Float] {
        requests.append((text, voice, tone))
        if let failure { throw failure }
        return [Float](repeating: 0.5, count: samplesPerSentence)
    }

    func cloneVoice(from recording: URL, to output: URL) async throws {
        try Data("cloned".utf8).write(to: output)
    }

    var texts: [String] { requests.map(\.text) }
    var voices: [URL?] { requests.map(\.voice) }
    var tones: [VoiceTone] { requests.map(\.tone) }
}

/// Plays nothing; tests move `playedSamples` and drain the queue by hand.
@MainActor
final class FakeAudioOutput: SpeechAudioOutput {
    private(set) var rate: Double?
    private(set) var queued: [[Float]] = []
    private(set) var stopCount = 0
    var playedSamples = 0
    var onDrained: (() -> Void)?
    var onEnqueue: ((Int) -> Void)?

    var isDrained: Bool { queued.isEmpty }

    func begin(rate: Double) {
        self.rate = rate
        queued = []
        playedSamples = 0
    }

    func enqueue(_ samples: [Float]) {
        queued.append(samples)
        onEnqueue?(queued.count)
    }

    func playAll() {
        playedSamples += queued.reduce(0) { $0 + $1.count }
        queued = []
        onDrained?()
    }

    func stop() {
        stopCount += 1
        queued = []
    }
}

private struct VoiceBroke: LocalizedError {
    var errorDescription: String? { "voice broke" }
}

@MainActor
final class ChatterboxSpeakerTests: XCTestCase {
    private let fact = "Kansas is in the middle. The center is near Lebanon."
    private var output: FakeAudioOutput!

    override func setUp() {
        output = FakeAudioOutput()
    }

    private func makeSpeaker(_ synthesizer: FakeSynthesizer, cache: SpeechAudioCache? = nil,
                             conds: URL? = nil, tone: VoiceTone = .storyteller) -> ChatterboxSpeaker {
        ChatterboxSpeaker(synthesizer: synthesizer, output: output, cache: cache, tickInterval: .milliseconds(5)) { _ in
            ChatterboxSpeaker.ResolvedVoice(conds: conds, cacheKey: "test", tone: tone)
        }
    }

    private func waitForEnqueued(_ count: Int) async {
        let queued = expectation(description: "\(count) sentences queued")
        output.onEnqueue = { if $0 == count { queued.fulfill() } }
        await fulfillment(of: [queued], timeout: 2)
    }

    func testSpeaksSentenceBySentenceWithPausesThenFinishes() async {
        let synthesizer = FakeSynthesizer(samplesPerSentence: 2_400)
        let speaker = makeSpeaker(synthesizer, tone: .bedtime)
        let finished = expectation(description: "finished")
        speaker.onFinish = { finished.fulfill() }

        speaker.speak(fact, settings: VoiceSettings(voiceId: "narrator.bedtime", speed: 1.1))
        XCTAssertTrue(speaker.isSpeaking)
        XCTAssertEqual(output.rate ?? 0, 1.1 * VoiceTone.bedtime.pace, accuracy: 0.0001)
        await waitForEnqueued(2)

        let texts = await synthesizer.texts
        XCTAssertEqual(texts, ["Kansas is in the middle.", "The center is near Lebanon."])
        let pause = Int(VoiceTone.bedtime.sentencePause * SpeechAudio.sampleRate)
        XCTAssertEqual(output.queued.map(\.count), [2_400 + pause, 2_400 + pause])
        XCTAssertTrue(speaker.isSpeaking, "still speaking until the audio has played")

        output.playAll()
        await fulfillment(of: [finished], timeout: 2)
        XCTAssertFalse(speaker.isSpeaking)
        XCTAssertEqual(speaker.status, .ready)
    }

    func testCaptionsFollowPlayback() async {
        let speaker = makeSpeaker(FakeSynthesizer(samplesPerSentence: 2_400))
        var spoken: [String] = []
        let reachedLebanon = expectation(description: "reached the last word")
        speaker.onProgress = { [fact] progress in
            XCTAssertEqual(progress.text, fact)
            let word = (fact as NSString).substring(with: progress.range)
            spoken.append(word)
            if word == "Lebanon." { reachedLebanon.fulfill() }
        }
        speaker.speak(fact, settings: .default)
        await waitForEnqueued(2)

        output.playedSamples = 10
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(spoken, ["Kansas"])
        output.playAll()
        await fulfillment(of: [reachedLebanon], timeout: 2)
        XCTAssertEqual(spoken.first, "Kansas")
    }

    func testStopCancelsWithoutFinishing() async {
        let speaker = makeSpeaker(FakeSynthesizer())
        speaker.onFinish = { XCTFail("a stopped fact does not report finishing") }
        speaker.speak(fact, settings: .default)
        speaker.stop()
        XCTAssertFalse(speaker.isSpeaking)
        XCTAssertEqual(output.stopCount, 1)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(output.queued.isEmpty, "audio made after stopping is thrown away")
    }

    func testAFailedVoiceStillFinishesSoTheGameGoesOn() async {
        let speaker = makeSpeaker(FakeSynthesizer(failure: VoiceBroke()))
        let finished = expectation(description: "finished")
        speaker.onFinish = { finished.fulfill() }
        speaker.speak(fact, settings: .default)
        await fulfillment(of: [finished], timeout: 2)
        XCTAssertEqual(speaker.status, .failed("voice broke"))
        XCTAssertTrue(output.queued.isEmpty)
    }

    func testFamilyVoicesPassTheirConditioningFile() async throws {
        let conds = URL(fileURLWithPath: "/tmp/nana-conds.safetensors")
        let synthesizer = FakeSynthesizer()
        let speaker = makeSpeaker(synthesizer, conds: conds)
        speaker.speak("Hello there.", settings: .default)
        await waitForEnqueued(1)
        let voices = await synthesizer.voices
        let tones = await synthesizer.tones
        XCTAssertEqual(voices, [conds])
        XCTAssertEqual(tones, [.storyteller])
    }

    func testCachedSentencesSkipTheModel() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = SpeechAudioCache(directory: directory)
        cache.store([Float](repeating: 0.2, count: 1_000), text: "Hello there.", voiceKey: "test", tone: .storyteller)
        let synthesizer = FakeSynthesizer()
        let speaker = makeSpeaker(synthesizer, cache: cache)
        speaker.speak("Hello there. Bye now.", settings: .default)
        await waitForEnqueued(2)
        let texts = await synthesizer.texts
        XCTAssertEqual(texts, ["Bye now."], "only the new sentence is generated")
        XCTAssertEqual(output.queued.first?.count, 1_000 + Int(VoiceTone.storyteller.sentencePause * SpeechAudio.sampleRate))
    }

    func testReportsHowFastNewSentencesAreMade() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = SpeechAudioCache(directory: directory)
        cache.store([Float](repeating: 0.2, count: 1_000), text: "Hello there.", voiceKey: "test", tone: .storyteller)
        let speaker = makeSpeaker(FakeSynthesizer(samplesPerSentence: 4_800), cache: cache)
        var measured: [(audio: Double, work: Double)] = []
        speaker.onSynthesized = { measured.append(($0, $1)) }
        speaker.speak("Hello there. Bye now.", settings: .default)
        await waitForEnqueued(2)
        XCTAssertEqual(measured.count, 1, "cached sentences say nothing about speed")
        XCTAssertEqual(measured.first?.audio ?? 0, 0.2, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(measured.first?.work ?? -1, 0)
    }

    func testPrepareReportsStatus() async {
        let ready = makeSpeaker(FakeSynthesizer())
        XCTAssertEqual(ready.status, .idle)
        await ready.prepare()
        XCTAssertEqual(ready.status, .ready)

        let broken = makeSpeaker(FakeSynthesizer(failure: VoiceBroke()))
        await broken.prepare()
        XCTAssertEqual(broken.status, .failed("voice broke"))
    }
}
