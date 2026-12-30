import Foundation

/// A grown-ups-only check in front of Settings, as Apple asks of apps in the Kids Category.
///
/// The question is a times-table fact spelled out in words ("What is seven times eight?"),
/// which a parent answers at a glance and a 6–8 year old usually cannot read and solve.
struct ParentalGateChallenge: Equatable, Sendable {
    /// Factors stay in 6...9 so every product has two digits and is past early times tables.
    static let factorRange = 6...9

    let left: Int
    let right: Int

    var answer: Int { left * right }

    var question: String {
        String(localized: "What is \(NumberWords.word(for: left)) times \(NumberWords.word(for: right))?",
               comment: "Parental gate question. The two numbers are spelled out in words, e.g. seven and eight")
    }

    /// True when the typed digits are the answer (leading zeros and spaces are ignored).
    func accepts(_ entry: String) -> Bool {
        Int(entry.trimmingCharacters(in: .whitespaces)) == answer
    }

    static func random<G: RandomNumberGenerator>(using generator: inout G) -> ParentalGateChallenge {
        ParentalGateChallenge(left: Int.random(in: factorRange, using: &generator),
                              right: Int.random(in: factorRange, using: &generator))
    }

    static func random() -> ParentalGateChallenge {
        var generator = SystemRandomNumberGenerator()
        return random(using: &generator)
    }

    /// A different question from `previous`, so a wrong guess can't just be retried.
    static func next<G: RandomNumberGenerator>(after previous: ParentalGateChallenge,
                                               using generator: inout G) -> ParentalGateChallenge {
        var challenge = random(using: &generator)
        while challenge == previous {
            challenge = random(using: &generator)
        }
        return challenge
    }
}

/// Spells small numbers as words for the parental gate, in the app's language.
enum NumberWords {
    private static let range = 0...10

    static func word(for number: Int, locale: Locale = AppLanguage.current.locale) -> String {
        guard range.contains(number) else { return String(number) }
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = locale
        return formatter.string(from: NSNumber(value: number)) ?? String(number)
    }

    /// The number a word stands for, or nil.
    static func number(for word: String, locale: Locale = AppLanguage.current.locale) -> Int? {
        range.first { self.word(for: $0, locale: locale).lowercased() == word.lowercased() }
    }
}

/// The web pages Settings links to. They must match the URLs entered in App Store Connect.
enum AppLinks {
    static let site = "https://www.sambobo.com/globetime/"
    // No force unwraps (lint rule); AppLinksTests checks both literals parse as https URLs.
    static let privacyPolicy = URL(string: site + "privacy.html") ?? fallback
    static let support = URL(string: site + "support.html") ?? fallback
    private static let fallback = URL(fileURLWithPath: "/")
}
