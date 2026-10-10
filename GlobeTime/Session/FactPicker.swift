import Foundation

/// Chooses which of a place's facts to tell on a spin.
///
/// The goal is for each fact to be seen three times, so facts already on their way
/// (one or two stars) are favored over brand-new ones, while mastered facts become rare.
/// The fact shown last time for the same place is never repeated immediately.
enum FactPicker {
    /// Relative chance of picking a fact that has been seen `views` times.
    static func weight(forViews views: Int) -> Double {
        switch views {
        case 0: return 1
        case 1: return 3
        case 2: return 5
        default: return 0.5
        }
    }

    /// - Returns: an index into the place's facts, or nil when there are none.
    static func chooseIndex(factCount: Int, views: (Int) -> Int, lastIndex: Int?,
                            using generator: inout some RandomNumberGenerator) -> Int? {
        guard factCount > 0 else { return nil }
        guard factCount > 1 else { return 0 }
        let candidates = (0..<factCount).filter { $0 != lastIndex }
        let weights = candidates.map { weight(forViews: views($0)) }
        let total = weights.reduce(0, +)
        var roll = Double.random(in: 0..<total, using: &generator)
        for (candidate, weight) in zip(candidates, weights) {
            if roll < weight { return candidate }
            roll -= weight
        }
        return candidates.last
    }
}
