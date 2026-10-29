import XCTest
@testable import GlobeTime

final class FactMaskerTests: XCTestCase {
    func testHidesThePlaceNameEverywhere() {
        let masked = FactMasker.mask("France has cheese. People in France love bread.", placeName: "France")
        XCTAssertEqual(masked.display, "??? has cheese. People in ??? love bread.")
        XCTAssertEqual(masked.spoken, "The mystery place has cheese. People in the mystery place love bread.")
        XCTAssertEqual(masked.maskedCount, 2)
    }

    func testKeepsAnExistingArticle() {
        let masked = FactMasker.mask("Kids in the United States eat pie.", placeName: "United States")
        XCTAssertEqual(masked.display, "Kids in the ??? eat pie.")
        XCTAssertEqual(masked.spoken, "Kids in the mystery place eat pie.")
    }

    func testIgnoresAccentsAndCase() {
        XCTAssertEqual(FactMasker.mask("Yaounde sits on hills.", placeName: "Yaoundé").display, "??? sits on hills.")
        XCTAssertEqual(FactMasker.mask("SÃO PAULO is huge.", placeName: "São Paulo").display, "??? is huge.")
    }

    func testOnlyMatchesWholeWords() {
        let masked = FactMasker.mask("Chadwick visited Lake Chad.", placeName: "Chad")
        XCTAssertEqual(masked.display, "Chadwick visited Lake ???.")
        XCTAssertEqual(FactMasker.mask("Kansas City has barbecue.", placeName: "Kansas").display, "??? City has barbecue.")
    }

    func testAlternateSpellings() {
        XCTAssertEqual(FactMasker.variants(of: "St. Louis"), ["Saint Louis", "St. Louis"])
        XCTAssertEqual(FactMasker.mask("Saint Louis has an arch.", placeName: "St. Louis").display, "??? has an arch.")
        XCTAssertEqual(FactMasker.mask("Washington has the White House.", placeName: "Washington, D.C.").display,
                       "??? has the White House.")
    }

    func testFactsWithoutTheNameAreUnchanged() {
        let masked = FactMasker.mask("Pandas eat bamboo.", placeName: "China")
        XCTAssertEqual(masked.display, "Pandas eat bamboo.")
        XCTAssertEqual(masked.maskedCount, 0)
    }

    func testMentions() {
        XCTAssertTrue(FactMasker.mentions("Peru", in: "Llamas live in Peru."))
        XCTAssertFalse(FactMasker.mentions("Peru", in: "Peruvian food is tasty."))
    }
}

@MainActor
final class QuizBuilderTests: XCTestCase {
    private var catalog: PlaceCatalog { TestAtlas.shared.catalog }

    private func repository(for ids: [String]) -> StaticFactRepository {
        StaticFactRepository(places: ids.compactMap { id in
            catalog[id].map { makePlace(id: $0.id, name: $0.name, level: $0.level, parentId: $0.parentId) }
        })
    }

    func testQuestionsUseTheExplorersReadingLevel() throws {
        var generator = SeededRandomNumberGenerator(seed: 1)
        let refs = (0..<6).map { FactRef(placeId: "country-fra", index: $0) }
        let facts = StaticFactRepository(places: [makePlace(id: "country-fra", name: "France", leveled: true)])
        let round = QuizBuilder.buildRound(from: refs, catalog: catalog, facts: facts, readingLevel: .starter, using: &generator)
        let question = try XCTUnwrap(round.first)
        XCTAssertEqual(question.readingLevel, .starter)
        XCTAssertEqual(question.text, question.fact.text(at: .starter))
        XCTAssertTrue(question.text.hasPrefix("Starter"))
        XCTAssertEqual(question.masked.display, question.text.replacingOccurrences(of: "France", with: "???"))
    }

    func testBuildsThreeChoiceQuestionsWithTheRightAnswer() {
        var generator = SeededRandomNumberGenerator(seed: 1)
        let refs = (0..<6).map { FactRef(placeId: "country-fra", index: $0) }
        let round = QuizBuilder.buildRound(from: refs, catalog: catalog, facts: repository(for: ["country-fra"]),
                                           using: &generator)
        XCTAssertEqual(round.count, QuizBuilder.roundLength)
        for question in round {
            XCTAssertEqual(question.choices.count, QuizBuilder.choiceCount)
            XCTAssertEqual(question.choices.filter { $0.id == "country-fra" }.count, 1)
            XCTAssertTrue(question.choices.allSatisfy { $0.level == .country })
            XCTAssertEqual(Set(question.choices.map(\.id)).count, question.choices.count, "no duplicate choices")
            XCTAssertFalse(question.masked.display.contains("France"))
            XCTAssertEqual(question.prompt, "Which country is this fact about?")
            XCTAssertTrue(question.spokenQuestion.hasPrefix("Which country is this fact about?"))
            XCTAssertTrue(question.spokenQuestion.contains("France"), "choices are read aloud too")
        }
        XCTAssertEqual(Set(round.map(\.id)).count, round.count, "no fact asked twice")
    }

    func testRoundsAreShortWhenFewFactsAreMastered() {
        var generator = SeededRandomNumberGenerator(seed: 2)
        let refs = [FactRef(placeId: "state-us-ks", index: 0), FactRef(placeId: "ocean-pacific", index: 1)]
        let round = QuizBuilder.buildRound(from: refs, catalog: catalog,
                                           facts: repository(for: ["state-us-ks", "ocean-pacific"]), using: &generator)
        XCTAssertEqual(round.count, 2)
        XCTAssertEqual(Set(round.map(\.answer.level)), [.state, .ocean])
        XCTAssertTrue(round.contains { $0.prompt == "Which ocean or sea is this fact about?" })
    }

    func testEmptyAndUnknownRefsGiveNoQuestions() {
        var generator = SeededRandomNumberGenerator(seed: 3)
        XCTAssertTrue(QuizBuilder.buildRound(from: [], catalog: catalog, facts: repository(for: []), using: &generator).isEmpty)
        let bogus = [FactRef(placeId: "country-nowhere", index: 0), FactRef(placeId: "country-fra", index: 99)]
        XCTAssertTrue(QuizBuilder.buildRound(from: bogus, catalog: catalog, facts: repository(for: ["country-fra"]),
                                             using: &generator).isEmpty)
    }

    func testVarietyOrderPutsOneFactPerPlaceFirst() {
        let refs = [FactRef(placeId: "a", index: 0), FactRef(placeId: "a", index: 1), FactRef(placeId: "b", index: 0)]
        XCTAssertEqual(QuizBuilder.varietyOrder(refs).map(\.key), ["a#0", "b#0", "a#1"])
    }

    func testWrongChoicesAreNeverNamedInTheFact() throws {
        var generator = SeededRandomNumberGenerator(seed: 4)
        let entry = try XCTUnwrap(catalog["country-fra"])
        let text = "France borders Spain, Italy, Germany, Belgium, Switzerland, and Luxembourg."
        for _ in 0..<30 {
            let wrong = QuizBuilder.wrongChoices(for: entry, factText: text, catalog: catalog, count: 2, using: &generator)
            XCTAssertEqual(wrong.count, 2)
            XCTAssertTrue(wrong.allSatisfy { !text.contains($0.name) }, "\(wrong.map(\.name))")
            XCTAssertFalse(wrong.contains { $0.id == WorldAtlas.antarcticaCountryId })
        }
    }

    func testRealContentProducesAFullRound() {
        var generator = SeededRandomNumberGenerator(seed: 5)
        let refs = ["country-jpn", "state-us-ca", "city-paris", "continent-africa", "ocean-atlantic"].flatMap { id in
            (0..<Place.expectedFactCount).map { FactRef(placeId: id, index: $0) }
        }
        let round = QuizBuilder.buildRound(from: refs, catalog: catalog, facts: BundleFactRepository(), using: &generator)
        XCTAssertEqual(round.count, QuizBuilder.roundLength)
        XCTAssertEqual(Set(round.map(\.ref.placeId)).count, QuizBuilder.roundLength, "one question per place when possible")
    }
}

@MainActor
final class QuizSessionTests: XCTestCase {
    private var spoken: [String] = []
    private var answers: [Bool] = []
    private var finished: (Int, Int)?

    private func makeQuiz(questionCount: Int) -> QuizSession {
        var generator = SeededRandomNumberGenerator(seed: 9)
        let catalog = TestAtlas.shared.catalog
        let refs = (0..<questionCount).map { FactRef(placeId: "country-fra", index: $0) }
        let facts = StaticFactRepository(places: [makePlace(id: "country-fra", name: "France")])
        let questions = QuizBuilder.buildRound(from: refs, catalog: catalog, facts: facts, using: &generator)
        return QuizSession(questions: questions,
                           speak: { [unowned self] in self.spoken.append($0) },
                           stopSpeaking: {},
                           onAnswer: { [unowned self] in self.answers.append($0) },
                           onFinish: { [unowned self] in self.finished = ($0, $1) })
    }

    private func wrongChoice(for quiz: QuizSession) -> CatalogEntry? {
        quiz.current?.choices.first { $0.id != quiz.current?.answer.id }
    }

    func testNoQuestionsMeansLocked() {
        let quiz = makeQuiz(questionCount: 0)
        XCTAssertEqual(quiz.state, .locked)
        quiz.start()
        XCTAssertTrue(spoken.isEmpty)
        XCTAssertNil(quiz.current)
    }

    func testAFullRound() throws {
        let quiz = makeQuiz(questionCount: 3)
        XCTAssertEqual(quiz.total, 3)
        quiz.start()
        XCTAssertEqual(spoken.last, quiz.current?.spokenQuestion)

        let first = try XCTUnwrap(quiz.current)
        quiz.answer(first.answer)
        XCTAssertEqual(quiz.state, .answered(choiceId: first.answer.id, correct: true))
        XCTAssertTrue(spoken.last?.hasPrefix("Yes! It's France!") ?? false)
        quiz.answer(first.answer)
        XCTAssertEqual(quiz.score, 1, "answering twice does not double count")
        quiz.next()

        let wrong = try XCTUnwrap(wrongChoice(for: quiz))
        quiz.answer(wrong)
        XCTAssertEqual(quiz.state, .answered(choiceId: wrong.id, correct: false))
        XCTAssertTrue(spoken.last?.hasPrefix("Good try! It's France.") ?? false)
        quiz.next()

        XCTAssertTrue(quiz.isLastQuestion)
        quiz.answer(try XCTUnwrap(quiz.current?.answer))
        quiz.next()
        XCTAssertEqual(quiz.state, .finished)
        XCTAssertEqual(quiz.score, 2)
        XCTAssertEqual(answers, [true, false, true])
        XCTAssertEqual(finished?.0, 2)
        XCTAssertEqual(finished?.1, 3)
        XCTAssertEqual(quiz.stars, 2)
        XCTAssertEqual(spoken.last, quiz.finishMessage)
    }

    func testNextBeforeAnsweringDoesNothing() {
        let quiz = makeQuiz(questionCount: 2)
        quiz.next()
        XCTAssertEqual(quiz.index, 0)
        XCTAssertEqual(quiz.state, .asking)
    }

    func testRepeatReadsQuestionThenRevealedFact() throws {
        let quiz = makeQuiz(questionCount: 1)
        quiz.repeatQuestion()
        XCTAssertEqual(spoken.last, quiz.current?.spokenQuestion)
        quiz.answer(try XCTUnwrap(quiz.current?.answer))
        quiz.repeatQuestion()
        XCTAssertEqual(spoken.last, quiz.current?.fact.text)
    }

    func testStarsAndMessages() throws {
        let perfect = makeQuiz(questionCount: 1)
        perfect.answer(try XCTUnwrap(perfect.current?.answer))
        perfect.next()
        XCTAssertEqual(perfect.stars, 3)
        XCTAssertTrue(perfect.finishMessage.hasPrefix("Wow!"))

        let zero = makeQuiz(questionCount: 1)
        zero.answer(try XCTUnwrap(wrongChoice(for: zero)))
        zero.next()
        XCTAssertEqual(zero.stars, 0)
        XCTAssertTrue(zero.finishMessage.contains("better explorer"))
    }
}
