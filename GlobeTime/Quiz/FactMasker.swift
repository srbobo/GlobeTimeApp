import Foundation

/// A fact with its place name hidden, ready to be a quiz question.
struct MaskedFact: Equatable, Sendable {
    /// Shown on screen, e.g. "??? is famous for the Eiffel Tower."
    let display: String
    /// Read aloud, e.g. "mystery place is famous for the Eiffel Tower."
    let spoken: String
    /// How many times the name was hidden (0 when the fact never mentions it).
    let maskedCount: Int
}

/// Hides a place's name inside a fact so kids can guess where it is from.
enum FactMasker {
    static let displayToken = "???"
    /// English "the mystery place"; other languages say it their own way.
    static var spokenToken: String { String(localized: "the mystery place", comment: "Read aloud where a quiz hides the place name") }
    private static let placeholder = "\u{FFFC}"
    private static let searchOptions: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Spellings a fact might use for a place: "St. Louis" → "Saint Louis", "Washington, D.C." → "Washington".
    static func variants(of name: String) -> [String] {
        var results = [name]
        if name.contains("St. ") { results.append(name.replacingOccurrences(of: "St. ", with: "Saint ")) }
        if let comma = name.firstIndex(of: ",") { results.append(String(name[..<comma])) }
        var seen = Set<String>()
        return results
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { ($0.count >= 3 || ($0.count == 2 && isIdeographic($0))) && seen.insert($0.lowercased()).inserted }
            .sorted { $0.count > $1.count }
    }

    /// True when `text` mentions `name` (or one of its spellings) as a whole word.
    static func mentions(_ name: String, in text: String, language: AppLanguage = .current) -> Bool {
        variants(of: name).contains { wholeWordRange(of: $0, in: text, from: text.startIndex, language: language) != nil }
    }

    static func mask(_ text: String, placeName: String, language: AppLanguage = .current) -> MaskedFact {
        var working = text
        var count = 0
        for variant in variants(of: placeName) {
            var searchStart = working.startIndex
            while let range = wholeWordRange(of: variant, in: working, from: searchStart, language: language) {
                let lower = working.distance(from: working.startIndex, to: range.lowerBound)
                working.replaceSubrange(range, with: placeholder)
                count += 1
                searchStart = working.index(working.startIndex, offsetBy: lower + placeholder.count)
            }
        }
        let display = working.replacingOccurrences(of: placeholder, with: displayToken)
        let spoken = language == .english ? spokenText(from: working) : spokenText(from: working, token: spokenToken)
        return MaskedFact(display: display, spoken: spoken, maskedCount: count)
    }

    /// Replaces the placeholder with "the mystery place", dropping an article already in front of it.
    private static func spokenText(from masked: String) -> String {
        var spoken = masked
        for article in ["the ", "The "] {
            spoken = spoken.replacingOccurrences(of: article + placeholder, with: article + "mystery place")
        }
        spoken = spoken.replacingOccurrences(of: placeholder, with: spokenToken)
        if spoken.hasPrefix(spokenToken) {
            spoken = "The" + spoken.dropFirst(3)
        }
        return spoken
    }

    /// Other languages have no "the" to fold in: the token replaces the name, capitalized at the start.
    private static func spokenText(from masked: String, token: String) -> String {
        let spoken = masked.replacingOccurrences(of: placeholder, with: token)
        guard masked.hasPrefix(placeholder), let first = spoken.first else { return spoken }
        return first.uppercased() + spoken.dropFirst()
    }

    /// Chinese has no spaces between words, so any match counts there.
    private static func wholeWordRange(of needle: String, in text: String, from start: String.Index,
                                       language: AppLanguage) -> Range<String.Index>? {
        guard language.separatesWordsWithSpaces else {
            return text.range(of: needle, options: searchOptions, range: start..<text.endIndex)
        }
        var searchStart = start
        while searchStart < text.endIndex,
              let range = text.range(of: needle, options: searchOptions, range: searchStart..<text.endIndex) {
            let beforeOK = range.lowerBound == text.startIndex || !isWordCharacter(text[text.index(before: range.lowerBound)])
            let afterOK = range.upperBound == text.endIndex || !isWordCharacter(text[range.upperBound])
            if beforeOK && afterOK { return range }
            searchStart = text.index(after: range.lowerBound)
        }
        return nil
    }

    /// Two-character Chinese names ("巴黎") are real names, unlike two Latin letters.
    private static func isIdeographic(_ name: String) -> Bool {
        name.unicodeScalars.allSatisfy { $0.properties.isIdeographic }
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }
}
