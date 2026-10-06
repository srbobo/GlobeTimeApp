import Foundation

/// A run of caption text that is either being spoken right now or not.
struct CaptionSegment: Equatable, Sendable {
    let text: String
    let isHighlighted: Bool
}

/// Splits caption text around the word currently being spoken.
enum CaptionHighlighter {
    /// Splits `text` into at most three segments: before, highlighted, after.
    static func segments(text: String, highlighting range: NSRange?) -> [CaptionSegment] {
        let nsText = text as NSString
        guard let range, range.location != NSNotFound, range.length > 0,
              range.location + range.length <= nsText.length else {
            return [CaptionSegment(text: text, isHighlighted: false)]
        }
        var result: [CaptionSegment] = []
        if range.location > 0 {
            result.append(CaptionSegment(text: nsText.substring(to: range.location), isHighlighted: false))
        }
        result.append(CaptionSegment(text: nsText.substring(with: range), isHighlighted: true))
        let end = range.location + range.length
        if end < nsText.length {
            result.append(CaptionSegment(text: nsText.substring(from: end), isHighlighted: false))
        }
        return result
    }

    /// UTF-16 ranges of each whitespace-separated word, used by the silent speaker.
    static func wordRanges(in text: String) -> [NSRange] {
        var ranges: [NSRange] = []
        let nsText = text as NSString
        var searchRange = NSRange(location: 0, length: nsText.length)
        let whitespace = CharacterSet.whitespacesAndNewlines
        while searchRange.length > 0 {
            let wordStart = nsText.rangeOfCharacter(from: whitespace.inverted, options: [], range: searchRange)
            guard wordStart.location != NSNotFound else { break }
            let afterStart = NSRange(location: wordStart.location, length: nsText.length - wordStart.location)
            let wordEnd = nsText.rangeOfCharacter(from: whitespace, options: [], range: afterStart)
            let end = wordEnd.location == NSNotFound ? nsText.length : wordEnd.location
            ranges.append(NSRange(location: wordStart.location, length: end - wordStart.location))
            searchRange = NSRange(location: end, length: nsText.length - end)
        }
        return ranges
    }
}
