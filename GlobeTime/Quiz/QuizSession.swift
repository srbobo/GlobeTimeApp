import Foundation
import Observation

/// Runs one quiz round: ask, answer, reveal, next, and a final score.
@MainActor
@Observable
final class QuizSession: Identifiable {
    enum State: Equatable {
        /// No mastered facts yet; the "keep exploring" screen is shown.
        case locked
        case asking
        case answered(choiceId: String, correct: Bool)
        case finished
    }

    let questions: [QuizQuestion]
    private(set) var index = 0
    private(set) var score = 0
    private(set) var state: State

    @ObservationIgnored private let speak: (String) -> Void
    @ObservationIgnored private let stopSpeaking: () -> Void
    @ObservationIgnored private let onAnswer: (Bool) -> Void
    @ObservationIgnored private let onFinish: (Int, Int) -> Void

    init(questions: [QuizQuestion], speak: @escaping (String) -> Void, stopSpeaking: @escaping () -> Void,
         onAnswer: @escaping (Bool) -> Void, onFinish: @escaping (_ score: Int, _ total: Int) -> Void) {
        self.questions = questions
        self.speak = speak
        self.stopSpeaking = stopSpeaking
        self.onAnswer = onAnswer
        self.onFinish = onFinish
        state = questions.isEmpty ? .locked : .asking
    }

    var current: QuizQuestion? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    var total: Int { questions.count }
    var isLastQuestion: Bool { index == questions.count - 1 }

    /// Reads the current question aloud. Call when the quiz screen appears.
    func start() {
        guard state == .asking, let question = current else { return }
        speak(question.spokenQuestion)
    }

    func repeatQuestion() {
        guard let question = current else { return }
        switch state {
        case .asking: speak(question.spokenQuestion)
        case .answered: speak(question.fact.text)
        default: break
        }
    }

    func answer(_ choice: CatalogEntry) {
        guard state == .asking, let question = current else { return }
        let correct = choice.id == question.answer.id
        if correct { score += 1 }
        state = .answered(choiceId: choice.id, correct: correct)
        onAnswer(correct)
        let reveal = correct
            ? "Yes! It's \(question.answer.nameWithArticle)!"
            : "Good try! It's \(question.answer.nameWithArticle)."
        speak("\(reveal) \(question.fact.text)")
    }

    func next() {
        guard case .answered = state else { return }
        if isLastQuestion {
            state = .finished
            stopSpeaking()
            onFinish(score, total)
            speak(finishMessage)
        } else {
            index += 1
            state = .asking
            start()
        }
    }

    /// Stars earned for the round: 3 for a perfect score, fewer otherwise.
    var stars: Int {
        guard total > 0 else { return 0 }
        let ratio = Double(score) / Double(total)
        if ratio >= 1 { return 3 }
        if ratio >= 0.6 { return 2 }
        return score > 0 ? 1 : 0
    }

    var finishMessage: String {
        switch stars {
        case 3: return "Wow! You got all \(total) right! You are a super explorer!"
        case 2: return "Great job! You got \(score) out of \(total) right!"
        default: return "You got \(score) out of \(total). Every spin makes you a better explorer!"
        }
    }
}
