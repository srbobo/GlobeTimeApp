import XCTest
@testable import GlobeTime

final class ParentalGateTests: XCTestCase {
    func testQuestionSpellsTheFactorsInWords() {
        let challenge = ParentalGateChallenge(left: 7, right: 8)
        XCTAssertEqual(challenge.question, "What is seven times eight?")
        XCTAssertEqual(challenge.answer, 56)
        XCTAssertFalse(challenge.question.contains(where: \.isNumber), "digits would make it easy for young readers")
    }

    func testAcceptsOnlyTheAnswer() {
        let challenge = ParentalGateChallenge(left: 6, right: 9)
        XCTAssertTrue(challenge.accepts("54"))
        XCTAssertTrue(challenge.accepts(" 54 "))
        XCTAssertFalse(challenge.accepts("45"))
        XCTAssertFalse(challenge.accepts("5"))
        XCTAssertFalse(challenge.accepts(""))
        XCTAssertFalse(challenge.accepts("fifty-four"))
    }

    func testRandomQuestionsStayInRangeAndHaveTwoDigitAnswers() {
        var generator = SeededRandomNumberGenerator(seed: 7)
        var seen = Set<Int>()
        for _ in 0..<200 {
            let challenge = ParentalGateChallenge.random(using: &generator)
            XCTAssertTrue(ParentalGateChallenge.factorRange.contains(challenge.left))
            XCTAssertTrue(ParentalGateChallenge.factorRange.contains(challenge.right))
            XCTAssertEqual(String(challenge.answer).count, 2)
            seen.insert(challenge.answer)
        }
        XCTAssertGreaterThan(seen.count, 5, "questions vary")
    }

    func testNextQuestionIsAlwaysDifferent() {
        var generator = SeededRandomNumberGenerator(seed: 3)
        var challenge = ParentalGateChallenge(left: 6, right: 6)
        for _ in 0..<100 {
            let next = ParentalGateChallenge.next(after: challenge, using: &generator)
            XCTAssertNotEqual(next, challenge)
            challenge = next
        }
    }

    func testSettingsLinksPointAtTheHostedPages() {
        for (url, page) in [(AppLinks.privacyPolicy, "privacy.html"), (AppLinks.support, "support.html")] {
            XCTAssertEqual(url.scheme, "https")
            XCTAssertEqual(url.host, "srbobo.github.io")
            XCTAssertEqual(url.lastPathComponent, page)
        }
    }

    func testNumberWordsRoundTrip() {
        for number in 0...10 {
            XCTAssertEqual(NumberWords.number(for: NumberWords.word(for: number)), number)
        }
        XCTAssertEqual(NumberWords.number(for: "Seven"), 7)
        XCTAssertNil(NumberWords.number(for: "eleven"))
        XCTAssertEqual(NumberWords.word(for: 12), "12")
    }
}
