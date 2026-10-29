import Foundation

/// One sentence of an utterance and its UTF-16 range in the full text.
struct SpeechSegment: Equatable, Sendable {
    let text: String
    let range: NSRange
}

/// When a word starts, in samples from the start of the utterance.
struct WordTiming: Equatable, Sendable {
    let range: NSRange
    let startSample: Int
}

/// Chatterbox returns audio without word timings, so captions estimate them: each
/// sentence is synthesized on its own, and its words are spread across the voiced
/// part of that sentence's audio in proportion to their length.
enum SpeechTimeline {
    /// Sentences of `text`, trimmed, with their ranges in `text`.
    static func sentences(in text: String) -> [SpeechSegment] {
        let nsText = text as NSString
        var segments: [SpeechSegment] = []
        nsText.enumerateSubstrings(in: NSRange(location: 0, length: nsText.length), options: .bySentences) { _, range, _, _ in
            if let trimmed = trimmedRange(range, in: nsText) {
                segments.append(SpeechSegment(text: nsText.substring(with: trimmed), range: trimmed))
            }
        }
        if segments.isEmpty, let whole = trimmedRange(NSRange(location: 0, length: nsText.length), in: nsText) {
            segments.append(SpeechSegment(text: nsText.substring(with: whole), range: whole))
        }
        return segments
    }

    /// Word start times for `segment`, whose audio is `samples` placed at `offset` in the utterance.
    static func wordTimings(for segment: SpeechSegment, in text: String, samples: [Float], offset: Int) -> [WordTiming] {
        let words = CaptionHighlighter.wordRanges(in: text).filter { NSIntersectionRange($0, segment.range).length > 0 }
        guard !words.isEmpty else { return [] }
        let voiced = voicedSpan(of: samples)
        let nsText = text as NSString
        let weights = words.map { weight(of: nsText.substring(with: $0)) }
        let total = weights.reduce(0, +)
        var timings: [WordTiming] = []
        var elapsed = 0.0
        for (word, wordWeight) in zip(words, weights) {
            let start = voiced.lowerBound + Int((elapsed / total) * Double(voiced.count))
            timings.append(WordTiming(range: word, startSample: offset + start))
            elapsed += wordWeight
        }
        return timings
    }

    /// The word being spoken at `sample`, or nil before the first word starts.
    static func word(at sample: Int, in timings: [WordTiming]) -> NSRange? {
        var low = 0
        var high = timings.count
        while low < high {
            let mid = (low + high) / 2
            if timings[mid].startSample <= sample { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : timings[low - 1].range
    }

    /// Samples between the first and last sound louder than `threshold`, so leading
    /// and trailing silence do not drag the captions.
    static func voicedSpan(of samples: [Float], threshold: Float = 0.02) -> Range<Int> {
        guard let first = samples.firstIndex(where: { abs($0) > threshold }),
              let last = samples.lastIndex(where: { abs($0) > threshold }) else {
            return 0..<samples.count
        }
        return first..<(last + 1)
    }

    /// Longer words take longer to say, a digit is read as a whole word ("2,080" is
    /// "two thousand eighty"), and a comma or dash adds a breath after the word.
    static func weight(of word: String) -> Double {
        let letters = word.filter(\.isLetter).count
        let digits = word.filter(\.isNumber).count
        let breath = [",", ";", ":", "—", "-"].contains { word.hasSuffix($0) } ? 3 : 0
        return Double(max(letters + digits * 4, 1) + 1 + breath)
    }

    private static func trimmedRange(_ range: NSRange, in text: NSString) -> NSRange? {
        let visible = CharacterSet.whitespacesAndNewlines.inverted
        let start = text.rangeOfCharacter(from: visible, options: [], range: range)
        guard start.location != NSNotFound else { return nil }
        let end = text.rangeOfCharacter(from: visible, options: .backwards, range: range)
        return NSRange(location: start.location, length: end.location + end.length - start.location)
    }
}
