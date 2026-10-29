import Foundation

/// How hard a fact's text is, from a first-book reader up to the original read-aloud text.
/// Lexile bands are approximate targets (see docs/READING_LEVELS_GUIDE.md), not official measures.
enum ReadingLevel: String, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case starter
    case early
    case growing
    case storyteller

    var id: String { rawValue }

    /// 1 (easiest) through 4.
    var number: Int { (ReadingLevel.allCases.firstIndex(of: self) ?? 0) + 1 }

    var title: String {
        switch self {
        case .starter: return "Starter"
        case .early: return "Early Reader"
        case .growing: return "Growing Reader"
        case .storyteller: return "Storyteller"
        }
    }

    /// Who the level suits, for grown-ups choosing it.
    var audience: String {
        switch self {
        case .starter: return "Just starting to read, about age 4 to 5"
        case .early: return "First grade, about age 6"
        case .growing: return "Second and third grade, about age 7 to 8"
        case .storyteller: return "Read aloud by a grown-up or the voice"
        }
    }

    var lexileBand: String {
        switch self {
        case .starter: return "about BR–100L"
        case .early: return "about 200L–400L"
        case .growing: return "about 450L–650L"
        case .storyteller: return "about 800L and up"
        }
    }

    /// The same fact at this level, so grown-ups can compare levels when choosing one.
    var sample: String {
        switch self {
        case .starter: return "The Eiffel Tower is very tall. It is in Paris!"
        case .early: return "The Eiffel Tower is in Paris. It is about 1,000 feet tall!"
        case .growing: return "The Eiffel Tower in Paris is about 1,000 feet tall. That is as tall as an 81-story building!"
        case .storyteller:
            return "The Eiffel Tower in Paris is about 1,000 feet tall, as tall as an 81-story building, "
                + "and long ago it was the tallest thing people had ever built."
        }
    }

    /// Bigger letters for newer readers.
    var captionSize: CGFloat {
        switch self {
        case .starter: return 30
        case .early: return 26
        case .growing: return 23
        case .storyteller: return 21
        }
    }

    var easier: ReadingLevel? { step(by: -1) }
    var harder: ReadingLevel? { step(by: 1) }

    private func step(by offset: Int) -> ReadingLevel? {
        let all = ReadingLevel.allCases
        guard let index = all.firstIndex(of: self), all.indices.contains(index + offset) else { return nil }
        return all[index + offset]
    }

    static func < (lhs: ReadingLevel, rhs: ReadingLevel) -> Bool {
        lhs.number < rhs.number
    }
}
