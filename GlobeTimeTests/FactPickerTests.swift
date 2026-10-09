import XCTest
@testable import GlobeTime

final class FactPickerTests: XCTestCase {
    func testWeightsFavorFactsOnTheirWayToThreeStars() {
        XCTAssertLessThan(FactPicker.weight(forViews: 0), FactPicker.weight(forViews: 1))
        XCTAssertLessThan(FactPicker.weight(forViews: 1), FactPicker.weight(forViews: 2))
        XCTAssertLessThan(FactPicker.weight(forViews: 3), FactPicker.weight(forViews: 0), "mastered facts become rare")
        XCTAssertEqual(FactPicker.weight(forViews: 9), FactPicker.weight(forViews: 3))
    }

    func testNeverRepeatsTheLastFactImmediately() {
        var generator = SeededRandomNumberGenerator(seed: 1)
        for last in 0..<25 {
            for _ in 0..<20 {
                let index = FactPicker.chooseIndex(factCount: 25, views: { _ in 0 }, lastIndex: last, using: &generator)
                XCTAssertNotEqual(index, last)
            }
        }
    }

    func testAlwaysReturnsAValidIndex() {
        var generator = SeededRandomNumberGenerator(seed: 2)
        for _ in 0..<500 {
            let index = FactPicker.chooseIndex(factCount: 25, views: { $0 % 5 }, lastIndex: nil, using: &generator)
            XCTAssertNotNil(index)
            XCTAssertTrue((0..<25).contains(index ?? -1))
        }
    }

    func testEdgeCases() {
        var generator = SeededRandomNumberGenerator(seed: 3)
        XCTAssertNil(FactPicker.chooseIndex(factCount: 0, views: { _ in 0 }, lastIndex: nil, using: &generator))
        XCTAssertEqual(FactPicker.chooseIndex(factCount: 1, views: { _ in 0 }, lastIndex: 0, using: &generator), 0,
                       "a place with one fact still has something to say")
        XCTAssertEqual(FactPicker.chooseIndex(factCount: 2, views: { _ in 0 }, lastIndex: 0, using: &generator), 1)
    }

    func testInProgressFactsArePickedMoreOften() {
        var generator = SeededRandomNumberGenerator(seed: 4)
        // Fact 0 has two stars; facts 1...9 are new.
        var hits = 0
        let trials = 4000
        for _ in 0..<trials where FactPicker.chooseIndex(factCount: 10, views: { $0 == 0 ? 2 : 0 }, lastIndex: nil,
                                                          using: &generator) == 0 {
            hits += 1
        }
        // Expected share: 5 / (5 + 9) ≈ 36%, versus 10% if picked uniformly.
        let share = Double(hits) / Double(trials)
        XCTAssertGreaterThan(share, 0.30)
        XCTAssertLessThan(share, 0.42)
    }

    func testSeededPickerIsDeterministic() {
        var first = SeededRandomNumberGenerator(seed: 42)
        var second = SeededRandomNumberGenerator(seed: 42)
        for _ in 0..<20 {
            XCTAssertEqual(FactPicker.chooseIndex(factCount: 25, views: { _ in 1 }, lastIndex: 3, using: &first),
                           FactPicker.chooseIndex(factCount: 25, views: { _ in 1 }, lastIndex: 3, using: &second))
        }
    }

    func testSplitMixProducesDifferentValuesForDifferentSeeds() {
        var a = SeededRandomNumberGenerator(seed: 1)
        var b = SeededRandomNumberGenerator(seed: 2)
        XCTAssertNotEqual(a.next(), b.next())
        var wrapped = AnyRandomGenerator(SeededRandomNumberGenerator(seed: 1))
        var plain = SeededRandomNumberGenerator(seed: 1)
        XCTAssertEqual(wrapped.next(), plain.next(), "the wrapper passes values straight through")
    }
}
