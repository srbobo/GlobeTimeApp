import XCTest
@testable import GlobeTime

final class SpeechTimelineTests: XCTestCase {
    private let text = "Kansas is in the middle. The center is near Lebanon, Kansas!"

    func testSplitsSentencesWithTheirRanges() {
        let sentences = SpeechTimeline.sentences(in: text)
        XCTAssertEqual(sentences.map(\.text), ["Kansas is in the middle.", "The center is near Lebanon, Kansas!"])
        for sentence in sentences {
            XCTAssertEqual((text as NSString).substring(with: sentence.range), sentence.text)
        }
    }

    func testTextWithoutPunctuationIsOneSentence() {
        XCTAssertEqual(SpeechTimeline.sentences(in: "  hello there  ").map(\.text), ["hello there"])
        XCTAssertTrue(SpeechTimeline.sentences(in: "   ").isEmpty)
    }

    func testWordsAreSpreadAcrossTheVoicedAudio() throws {
        let sentence = try XCTUnwrap(SpeechTimeline.sentences(in: text).first)
        // 1,000 silent samples, 10,000 of speech, 1,000 silent.
        let samples = [Float](repeating: 0, count: 1_000) + [Float](repeating: 0.5, count: 10_000)
            + [Float](repeating: 0, count: 1_000)
        let timings = SpeechTimeline.wordTimings(for: sentence, in: text, samples: samples, offset: 500)
        XCTAssertEqual(timings.map { (text as NSString).substring(with: $0.range) }, ["Kansas", "is", "in", "the", "middle."])
        XCTAssertEqual(timings.first?.startSample, 1_500, "the first word starts where the sound starts")
        XCTAssertEqual(timings.map(\.startSample), timings.map(\.startSample).sorted())
        XCTAssertLessThan(try XCTUnwrap(timings.last?.startSample), 11_500)
        let gaps = zip(timings.dropFirst(), timings).map { $0.startSample - $1.startSample }
        XCTAssertGreaterThan(gaps[0], gaps[1], "\"Kansas\" takes longer to say than \"is\"")
    }

    func testFindsTheWordAtASample() {
        let timings = [
            WordTiming(range: NSRange(location: 0, length: 3), startSample: 100),
            WordTiming(range: NSRange(location: 4, length: 5), startSample: 400),
            WordTiming(range: NSRange(location: 10, length: 2), startSample: 900),
        ]
        XCTAssertNil(SpeechTimeline.word(at: 50, in: timings))
        XCTAssertEqual(SpeechTimeline.word(at: 100, in: timings)?.location, 0)
        XCTAssertEqual(SpeechTimeline.word(at: 899, in: timings)?.location, 4)
        XCTAssertEqual(SpeechTimeline.word(at: 5_000, in: timings)?.location, 10)
        XCTAssertNil(SpeechTimeline.word(at: 10, in: []))
    }

    func testVoicedSpanIgnoresSilence() {
        XCTAssertEqual(SpeechTimeline.voicedSpan(of: [0, 0, 0.3, 0.01, -0.4, 0]), 2..<5)
        XCTAssertEqual(SpeechTimeline.voicedSpan(of: [0, 0, 0]), 0..<3, "all silence keeps the whole clip")
    }

    func testNumbersAndPausesWeighMore() {
        XCTAssertGreaterThan(SpeechTimeline.weight(of: "2,080"), SpeechTimeline.weight(of: "about"))
        XCTAssertGreaterThan(SpeechTimeline.weight(of: "Lebanon,"), SpeechTimeline.weight(of: "Lebanon"))
        XCTAssertEqual(SpeechTimeline.weight(of: "a"), 2)
    }
}
