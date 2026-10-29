import XCTest
@testable import GlobeTime

final class SpeechAudioCacheTests: XCTestCase {
    private var directory: URL!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSamplesRoundTripAsSixteenBit() {
        let samples: [Float] = [0, 0.5, -0.5, 1, -1, 2, -2]
        let decoded = SpeechAudioCache.decode(SpeechAudioCache.encode(samples))
        XCTAssertEqual(decoded.count, samples.count)
        for (original, restored) in zip(samples, decoded) {
            XCTAssertEqual(restored, max(-1, min(1, original)), accuracy: 0.0001)
        }
    }

    func testStoresAndFindsAudioPerVoiceAndTone() {
        let cache = SpeechAudioCache(directory: directory)
        XCTAssertNil(cache.samples(text: "Hello.", voiceKey: "narrator", tone: .storyteller))
        cache.store([0.25, -0.25], text: "Hello.", voiceKey: "narrator", tone: .storyteller)
        XCTAssertEqual(cache.samples(text: "Hello.", voiceKey: "narrator", tone: .storyteller)?.count, 2)
        XCTAssertNil(cache.samples(text: "Hello.", voiceKey: "narrator", tone: .bedtime))
        XCTAssertNil(cache.samples(text: "Hello.", voiceKey: "grandpa", tone: .storyteller))
        XCTAssertNil(cache.samples(text: "Hello!", voiceKey: "narrator", tone: .storyteller))
    }

    func testRemovesEveryClipOfOneVoice() {
        let cache = SpeechAudioCache(directory: directory)
        let family = UUID().uuidString
        cache.store([0.1], text: "One.", voiceKey: family, tone: .storyteller)
        cache.store([0.1], text: "Two.", voiceKey: family, tone: .storyteller)
        cache.store([0.1], text: "One.", voiceKey: "narrator", tone: .storyteller)
        cache.removeAll(voiceKey: family)
        XCTAssertNil(cache.samples(text: "One.", voiceKey: family, tone: .storyteller))
        XCTAssertNil(cache.samples(text: "Two.", voiceKey: family, tone: .storyteller))
        XCTAssertNotNil(cache.samples(text: "One.", voiceKey: "narrator", tone: .storyteller))
    }

    func testOldestAudioIsRemovedPastTheLimit() throws {
        let cache = SpeechAudioCache(directory: directory, byteLimit: 2_500)
        let clip = [Float](repeating: 0.1, count: 500)   // 1,000 bytes each
        cache.store(clip, text: "First.", voiceKey: "narrator", tone: .storyteller)
        let first = cache.fileURL(text: "First.", voiceKey: "narrator", tone: .storyteller)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: first.path)
        cache.store(clip, text: "Second.", voiceKey: "narrator", tone: .storyteller)
        cache.store(clip, text: "Third.", voiceKey: "narrator", tone: .storyteller)
        XCTAssertNil(cache.samples(text: "First.", voiceKey: "narrator", tone: .storyteller))
        XCTAssertNotNil(cache.samples(text: "Second.", voiceKey: "narrator", tone: .storyteller))
        XCTAssertNotNil(cache.samples(text: "Third.", voiceKey: "narrator", tone: .storyteller))
    }
}
