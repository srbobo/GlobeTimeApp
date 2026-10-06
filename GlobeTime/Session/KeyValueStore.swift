import Foundation

/// Tiny persistence abstraction so game state can be tested without UserDefaults.
protocol KeyValueStoring: AnyObject {
    func integerArray(forKey key: String) -> [Int]?
    func set(_ value: [Int]?, forKey key: String)
    func bool(forKey key: String) -> Bool?
    func set(_ value: Bool?, forKey key: String)
    func string(forKey key: String) -> String?
    func set(_ value: String?, forKey key: String)
    func double(forKey key: String) -> Double?
    func set(_ value: Double?, forKey key: String)
    func removeAll(withPrefix prefix: String)
}

final class UserDefaultsStore: KeyValueStoring {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func integerArray(forKey key: String) -> [Int]? {
        defaults.array(forKey: key) as? [Int]
    }

    func set(_ value: [Int]?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func bool(forKey key: String) -> Bool? {
        defaults.object(forKey: key) == nil ? nil : defaults.bool(forKey: key)
    }

    func set(_ value: Bool?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    func set(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func double(forKey key: String) -> Double? {
        defaults.object(forKey: key) == nil ? nil : defaults.double(forKey: key)
    }

    func set(_ value: Double?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func removeAll(withPrefix prefix: String) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}

final class InMemoryStore: KeyValueStoring {
    private var storage: [String: Any] = [:]

    init() {}

    func integerArray(forKey key: String) -> [Int]? { storage[key] as? [Int] }
    func set(_ value: [Int]?, forKey key: String) { storage[key] = value }
    func bool(forKey key: String) -> Bool? { storage[key] as? Bool }
    func set(_ value: Bool?, forKey key: String) { storage[key] = value }
    func string(forKey key: String) -> String? { storage[key] as? String }
    func set(_ value: String?, forKey key: String) { storage[key] = value }
    func double(forKey key: String) -> Double? { storage[key] as? Double }
    func set(_ value: Double?, forKey key: String) { storage[key] = value }

    func removeAll(withPrefix prefix: String) {
        storage = storage.filter { !$0.key.hasPrefix(prefix) }
    }

    var count: Int { storage.count }
}
