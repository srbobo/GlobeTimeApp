import XCTest
@testable import GlobeTime

final class AppConfigurationTests: XCTestCase {
    func testDefaultsCenterOnTheUnitedStates() {
        let config = AppConfiguration.parse(arguments: ["GlobeTime"])
        XCTAssertFalse(config.isUITesting)
        XCTAssertNil(config.randomSeed)
        XCTAssertEqual(config.initialCenter.latitude, 35)
        XCTAssertEqual(config.initialCenter.longitude, -95)
    }

    func testParsesUITestingArguments() {
        let arguments = ["app", "-uiTesting", "-initialLatitude", "0", "-initialLongitude", "-150", "-randomSeed", "9"]
        let config = AppConfiguration.parse(arguments: arguments)
        XCTAssertTrue(config.isUITesting)
        XCTAssertEqual(config.randomSeed, 9)
        XCTAssertEqual(config.initialCenter, GeoCoordinate(latitude: 0, longitude: -150))
    }

    func testIgnoresMalformedValues() {
        let config = AppConfiguration.parse(arguments: ["app", "-initialLatitude", "north", "-randomSeed", "-1", "-unknownFlag"])
        XCTAssertEqual(config.initialCenter.latitude, 35)
        XCTAssertNil(config.randomSeed)
    }

    func testTrailingFlagWithoutValueIsSafe() {
        let config = AppConfiguration.parse(arguments: ["app", "-initialLongitude"])
        XCTAssertEqual(config.initialCenter.longitude, -95)
    }
}

@MainActor
final class AppSettingsTests: XCTestCase {
    func testDefaults() {
        let settings = AppSettings(store: InMemoryStore())
        XCTAssertNil(settings.voiceIdentifier)
        XCTAssertEqual(settings.speechRate, VoiceSettings.default.rate)
        XCTAssertTrue(settings.autoRead)
    }

    func testChangesPersistToTheStore() {
        let store = InMemoryStore()
        let settings = AppSettings(store: store)
        settings.voiceIdentifier = "com.apple.voice.premium.en-US.Zoe"
        settings.speechRate = 0.55
        settings.autoRead = false
        let reloaded = AppSettings(store: store)
        XCTAssertEqual(reloaded.voiceIdentifier, "com.apple.voice.premium.en-US.Zoe")
        XCTAssertEqual(reloaded.speechRate, 0.55)
        XCTAssertFalse(reloaded.autoRead)
        XCTAssertEqual(reloaded.voiceSettings, VoiceSettings(voiceIdentifier: "com.apple.voice.premium.en-US.Zoe", rate: 0.55, pitch: 1.0))
    }

    func testUserDefaultsStoreRoundTrips() {
        let suite = "GlobeTimeTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return XCTFail("no suite") }
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsStore(defaults: defaults)
        XCTAssertNil(store.bool(forKey: "flag"))
        store.set(true, forKey: "flag")
        store.set([1, 2, 3], forKey: "heardFacts.x")
        store.set("voice", forKey: "voice")
        store.set(0.5, forKey: "rate")
        XCTAssertEqual(store.bool(forKey: "flag"), true)
        XCTAssertEqual(store.integerArray(forKey: "heardFacts.x"), [1, 2, 3])
        XCTAssertEqual(store.string(forKey: "voice"), "voice")
        XCTAssertEqual(store.double(forKey: "rate"), 0.5)
        store.removeAll(withPrefix: "heardFacts.")
        XCTAssertNil(store.integerArray(forKey: "heardFacts.x"))
        XCTAssertEqual(store.bool(forKey: "flag"), true)
    }
}
