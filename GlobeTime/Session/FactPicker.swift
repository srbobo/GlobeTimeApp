import Foundation

/// Chooses which of a place's 25 facts to tell next. Every fact is heard once
/// before any repeats, and progress survives app restarts.
struct FactPicker {
    static let keyPrefix = "heardFacts."

    private let store: KeyValueStoring
    private var generator: any RandomNumberGenerator

    init(store: KeyValueStoring, generator: any RandomNumberGenerator = SystemRandomNumberGenerator()) {
        self.store = store
        self.generator = generator
    }

    /// Indices already heard for a place.
    func heardIndices(for placeId: String) -> [Int] {
        store.integerArray(forKey: FactPicker.keyPrefix + placeId) ?? []
    }

    func heardCount(for placeId: String) -> Int {
        heardIndices(for: placeId).count
    }

    /// Picks an unheard fact, records it, and returns it. When all facts have
    /// been heard the slate is wiped, avoiding an immediate repeat of the last one.
    mutating func nextFact(for place: Place) -> Fact? {
        guard !place.facts.isEmpty else { return nil }
        let key = FactPicker.keyPrefix + place.id
        var heard = heardIndices(for: place.id).filter { $0 >= 0 && $0 < place.facts.count }
        var unheard = Array(place.facts.indices).filter { !heard.contains($0) }
        if unheard.isEmpty {
            let last = heard.last
            heard = []
            unheard = Array(place.facts.indices).filter { $0 != last }
            if unheard.isEmpty { unheard = Array(place.facts.indices) }
        }
        let index = unheard[Int(generator.next() % UInt64(unheard.count))]
        heard.append(index)
        store.set(heard, forKey: key)
        return place.facts[index]
    }

    func resetAll() {
        store.removeAll(withPrefix: FactPicker.keyPrefix)
    }
}
