import Foundation

/// Everything Globe Time remembers about one explorer's learning.
struct ExplorerProgress: Codable, Equatable, Sendable {
    /// Seeing a fact this many times "masters" it and unlocks it for the quiz.
    static let masteryViews = 3

    /// How many times each fact has been shown, keyed by `FactRef.key`.
    var factViews: [String: Int] = [:]
    /// The fact index shown most recently for each place, so the next spin avoids an instant repeat.
    var lastFactIndex: [String: Int] = [:]
    /// Calendar days (yyyy-MM-dd) on which the explorer heard a fact or answered a quiz question.
    var activeDays: Set<String> = []
    var quizzesPlayed = 0
    var quizQuestionsAnswered = 0
    var quizAnswersCorrect = 0

    func views(of ref: FactRef) -> Int {
        factViews[ref.key] ?? 0
    }

    func views(placeId: String, index: Int) -> Int {
        views(of: FactRef(placeId: placeId, index: index))
    }

    /// Counts one more showing of a fact and returns the new total.
    @discardableResult
    mutating func recordView(of ref: FactRef) -> Int {
        let total = views(of: ref) + 1
        factViews[ref.key] = total
        lastFactIndex[ref.placeId] = ref.index
        return total
    }

    /// Facts seen at least `masteryViews` times, in a stable order.
    var masteredFacts: [FactRef] {
        factViews.compactMap { key, count in
            count >= ExplorerProgress.masteryViews ? FactRef(key: key) : nil
        }
        .sorted()
    }

    /// Facts seen at least once but not yet mastered.
    var factsInProgress: [FactRef] {
        factViews.compactMap { key, count in
            (1..<ExplorerProgress.masteryViews).contains(count) ? FactRef(key: key) : nil
        }
        .sorted()
    }

    var factsSeenCount: Int { factViews.values.filter { $0 > 0 }.count }
    var masteredCount: Int { factViews.values.filter { $0 >= ExplorerProgress.masteryViews }.count }

    /// Marks a day as active. Returns true when this is the first activity of that day.
    @discardableResult
    mutating func recordActivity(dayKey: String) -> Bool {
        activeDays.insert(dayKey).inserted
    }

    mutating func recordQuizAnswer(correct: Bool) {
        quizQuestionsAnswered += 1
        if correct { quizAnswersCorrect += 1 }
    }
}
