import XCTest
@testable import GlobeTime

final class FactPickerTests: XCTestCase {
    func testHearsEveryFactOnceBeforeRepeating() {
        let place = makePlace()
        var picker = FactPicker(store: InMemoryStore(), generator: SeededRandomNumberGenerator(seed: 7))
        var seen: Set<String> = []
        for _ in 0..<Place.expectedFactCount {
            guard let fact = picker.nextFact(for: place) else { return XCTFail("no fact") }
            XCTAssertTrue(seen.insert(fact.text).inserted, "repeated \(fact.text) before all were heard")
        }
        XCTAssertEqual(seen.count, Place.expectedFactCount)
        XCTAssertEqual(picker.heardCount(for: place.id), Place.expectedFactCount)
    }

    func testAfterAllHeardTheSlateResetsWithoutImmediateRepeat() {
        let place = makePlace()
        var picker = FactPicker(store: InMemoryStore(), generator: SeededRandomNumberGenerator(seed: 3))
        var last: Fact?
        for _ in 0..<Place.expectedFactCount {
            last = picker.nextFact(for: place)
        }
        let next = picker.nextFact(for: place)
        XCTAssertNotNil(next)
        XCTAssertNotEqual(next, last)
        XCTAssertEqual(picker.heardCount(for: place.id), 1)
    }

    func testProgressPersistsInTheStore() {
        let store = InMemoryStore()
        let place = makePlace()
        var first = FactPicker(store: store, generator: SeededRandomNumberGenerator(seed: 1))
        let heardFirst = (0..<5).compactMap { _ in first.nextFact(for: place) }
        var second = FactPicker(store: store, generator: SeededRandomNumberGenerator(seed: 99))
        XCTAssertEqual(second.heardCount(for: place.id), 5)
        for _ in 0..<(Place.expectedFactCount - 5) {
            let fact = second.nextFact(for: place)
            XCTAssertFalse(heardFirst.contains { $0 == fact }, "a new picker must not repeat already-heard facts")
        }
    }

    func testSeededPickerIsDeterministic() {
        let place = makePlace()
        var a = FactPicker(store: InMemoryStore(), generator: SeededRandomNumberGenerator(seed: 42))
        var b = FactPicker(store: InMemoryStore(), generator: SeededRandomNumberGenerator(seed: 42))
        for _ in 0..<10 {
            XCTAssertEqual(a.nextFact(for: place), b.nextFact(for: place))
        }
    }

    func testResetClearsOnlyFactProgress() {
        let store = InMemoryStore()
        store.set(true, forKey: "settings.autoRead")
        var picker = FactPicker(store: store, generator: SeededRandomNumberGenerator(seed: 1))
        _ = picker.nextFact(for: makePlace())
        picker.resetAll()
        XCTAssertEqual(picker.heardCount(for: "country-test"), 0)
        XCTAssertEqual(store.bool(forKey: "settings.autoRead"), true)
    }

    func testStaleIndicesFromAnOlderContentVersionAreIgnored() {
        let store = InMemoryStore()
        store.set([0, 1, 99, -4], forKey: FactPicker.keyPrefix + "country-test")
        var picker = FactPicker(store: store, generator: SeededRandomNumberGenerator(seed: 5))
        let place = makePlace(count: 3)
        let fact = picker.nextFact(for: place)
        XCTAssertEqual(fact?.text, place.facts[2].text, "only index 2 is unheard and valid")
    }

    func testEmptyPlaceYieldsNoFact() {
        var picker = FactPicker(store: InMemoryStore())
        XCTAssertNil(picker.nextFact(for: makePlace(count: 0)))
    }

    func testSplitMixProducesDifferentValuesForDifferentSeeds() {
        var a = SeededRandomNumberGenerator(seed: 1)
        var b = SeededRandomNumberGenerator(seed: 2)
        XCTAssertNotEqual(a.next(), b.next())
        var c = SeededRandomNumberGenerator(seed: 1)
        var d = SeededRandomNumberGenerator(seed: 1)
        XCTAssertEqual(c.next(), d.next())
    }
}
