import XCTest
@testable import GlobeTime

final class CaptionHighlighterTests: XCTestCase {
    func testNoRangeYieldsSingleSegment() {
        let segments = CaptionHighlighter.segments(text: "Hello world", highlighting: nil)
        XCTAssertEqual(segments, [CaptionSegment(text: "Hello world", isHighlighted: false)])
    }

    func testMiddleWordIsSplitIntoThreeSegments() {
        let segments = CaptionHighlighter.segments(text: "The big globe spins", highlighting: NSRange(location: 4, length: 3))
        XCTAssertEqual(segments, [
            CaptionSegment(text: "The ", isHighlighted: false),
            CaptionSegment(text: "big", isHighlighted: true),
            CaptionSegment(text: " globe spins", isHighlighted: false),
        ])
        XCTAssertEqual(segments.map(\.text).joined(), "The big globe spins")
    }

    func testFirstAndLastWords() {
        let first = CaptionHighlighter.segments(text: "Spin it", highlighting: NSRange(location: 0, length: 4))
        XCTAssertEqual(first.count, 2)
        XCTAssertTrue(first[0].isHighlighted)
        let last = CaptionHighlighter.segments(text: "Spin it", highlighting: NSRange(location: 5, length: 2))
        XCTAssertEqual(last.count, 2)
        XCTAssertTrue(last[1].isHighlighted)
    }

    func testOutOfBoundsRangeIsIgnored() {
        let segments = CaptionHighlighter.segments(text: "Short", highlighting: NSRange(location: 3, length: 10))
        XCTAssertEqual(segments.count, 1)
        XCTAssertFalse(segments[0].isHighlighted)
        XCTAssertEqual(CaptionHighlighter.segments(text: "Short", highlighting: NSRange(location: NSNotFound, length: 0)).count, 1)
    }

    func testHighlightWithEmoji() {
        let text = "Wow 🌍 world"
        let ranges = CaptionHighlighter.wordRanges(in: text)
        XCTAssertEqual(ranges.count, 3)
        let segments = CaptionHighlighter.segments(text: text, highlighting: ranges[1])
        XCTAssertEqual(segments[1].text, "🌍")
        XCTAssertEqual(segments.map(\.text).joined(), text)
    }

    func testWordRangesSplitOnWhitespace() {
        let ranges = CaptionHighlighter.wordRanges(in: "  one two   three ")
        XCTAssertEqual(ranges.map(\.location), [2, 6, 12])
        XCTAssertEqual(ranges.map(\.length), [3, 3, 5])
        XCTAssertTrue(CaptionHighlighter.wordRanges(in: "   ").isEmpty)
        XCTAssertTrue(CaptionHighlighter.wordRanges(in: "").isEmpty)
    }
}
