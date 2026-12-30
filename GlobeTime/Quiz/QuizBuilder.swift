import Foundation

/// One multiple-choice question: "Which country is this fact about?"
struct QuizQuestion: Identifiable, Equatable, Sendable {
    let ref: FactRef
    let answer: CatalogEntry
    let fact: Fact
    /// The fact at the explorer's reading level, shown once the answer is revealed.
    let text: String
    let readingLevel: ReadingLevel
    let masked: MaskedFact
    /// The answer plus wrong choices, already shuffled.
    let choices: [CatalogEntry]

    var id: String { ref.key }

    var prompt: String {
        switch answer.level {
        case .continent: return String(localized: "Which continent is this fact about?")
        case .ocean: return String(localized: "Which ocean or sea is this fact about?")
        case .country: return String(localized: "Which country is this fact about?")
        case .state: return String(localized: "Which state is this fact about?")
        case .city: return String(localized: "Which city is this fact about?")
        }
    }

    /// What the voice reads: the prompt, the hidden-name fact, and the choices.
    var spokenQuestion: String {
        let names = choices.map(\.nameWithArticle)
        let list: String
        if names.count > 1 {
            let separator = String(localized: ", ", comment: "Separator between items in a spoken list")
            list = String(localized: "\(names.dropLast().joined(separator: separator)), or \(names.last ?? "")",
                          comment: "Last two items of a spoken list; the first is the items before it joined together")
        } else {
            list = names.first ?? ""
        }
        return "\(prompt) \(masked.spoken) " + String(localized: "Is it \(list)?", comment: "Spoken quiz question ending")
    }
}

/// Builds quiz rounds from the facts an explorer has mastered.
enum QuizBuilder {
    static let roundLength = 5
    static let choiceCount = 3
    /// Never offered as a wrong answer (it shares its name with the continent).
    static let excludedChoiceIds: Set<String> = [WorldAtlas.antarcticaCountryId]

    static func buildRound(from refs: [FactRef], catalog: PlaceCatalog, facts: FactProviding,
                           readingLevel: ReadingLevel = .storyteller, length: Int = roundLength,
                           using generator: inout some RandomNumberGenerator) -> [QuizQuestion] {
        let ordered = varietyOrder(refs.shuffled(using: &generator))
        var questions: [QuizQuestion] = []
        for ref in ordered where questions.count < length {
            if let question = makeQuestion(for: ref, catalog: catalog, facts: facts, readingLevel: readingLevel,
                                           using: &generator) {
                questions.append(question)
            }
        }
        return questions
    }

    /// Puts one fact from each place first so a round visits as many places as possible.
    static func varietyOrder(_ refs: [FactRef]) -> [FactRef] {
        var seenPlaces = Set<String>()
        var first: [FactRef] = []
        var rest: [FactRef] = []
        for ref in refs {
            if seenPlaces.insert(ref.placeId).inserted {
                first.append(ref)
            } else {
                rest.append(ref)
            }
        }
        return first + rest
    }

    static func makeQuestion(for ref: FactRef, catalog: PlaceCatalog, facts: FactProviding,
                             readingLevel: ReadingLevel = .storyteller,
                             using generator: inout some RandomNumberGenerator) -> QuizQuestion? {
        guard let entry = catalog[ref.placeId],
              let place = try? facts.place(id: ref.placeId),
              place.facts.indices.contains(ref.index) else { return nil }
        let fact = place.facts[ref.index]
        let text = fact.text(at: readingLevel)
        let wrong = wrongChoices(for: entry, factText: text, catalog: catalog, count: choiceCount - 1, using: &generator)
        guard wrong.count == choiceCount - 1 else { return nil }
        let choices = ([entry] + wrong).shuffled(using: &generator)
        return QuizQuestion(ref: ref, answer: entry, fact: fact, text: text, readingLevel: readingLevel,
                            masked: FactMasker.mask(text, placeName: entry.name), choices: choices)
    }

    /// Same-level places that the fact does not mention, so no wrong answer is given away by the text.
    static func wrongChoices(for entry: CatalogEntry, factText: String, catalog: PlaceCatalog, count: Int,
                             using generator: inout some RandomNumberGenerator) -> [CatalogEntry] {
        let pool = catalog.entries(of: entry.level).filter { candidate in
            candidate.id != entry.id
                && candidate.name != entry.name
                && !excludedChoiceIds.contains(candidate.id)
                && !FactMasker.mentions(candidate.name, in: factText)
        }
        return Array(pool.shuffled(using: &generator).prefix(count))
    }
}
