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

    func testReduceMotionFlag() {
        XCTAssertFalse(AppConfiguration.parse(arguments: ["app"]).reducesMotion)
        let config = AppConfiguration.parse(arguments: ["app", "-reduceMotion", "-randomSeed", "3"])
        XCTAssertTrue(config.reducesMotion)
        XCTAssertEqual(config.randomSeed, 3, "the flag takes no value, so the next one still parses")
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

    func testParsesExplorerSeeds() {
        let config = AppConfiguration.parse(arguments: [
            "app", "-explorer", "Ava:girl", "-explorer", "Leo:BOY", "-explorer", "bad", "-masteredPlace", "country-fra",
            "-masteredPlace", "-pastStreakDays", "-pastStreakDays", "4",
        ])
        XCTAssertEqual(config.seedExplorers, [.init(name: "Ava", avatar: .girl), .init(name: "Leo", avatar: .boy)])
        XCTAssertEqual(config.masteredPlaces, ["country-fra"])
        XCTAssertEqual(config.pastStreakDays, 4)
        XCTAssertNil(AppConfiguration.SeedExplorer(argument: "Ava:robot"))
        XCTAssertNil(AppConfiguration.SeedExplorer(argument: " :girl"))
    }

    func testParsesExplorerReadingLevels() {
        XCTAssertEqual(AppConfiguration.SeedExplorer(argument: "Ava:girl:Starter"),
                       .init(name: "Ava", avatar: .girl, readingLevel: .starter))
        XCTAssertEqual(AppConfiguration.SeedExplorer(argument: "Leo:boy")?.readingLevel, .storyteller)
        XCTAssertNil(AppConfiguration.SeedExplorer(argument: "Leo:boy:expert"))
    }

    func testTrailingFlagWithoutValueIsSafe() {
        let config = AppConfiguration.parse(arguments: ["app", "-initialLongitude"])
        XCTAssertEqual(config.initialCenter.longitude, -95)
    }
}

@MainActor
final class AppModelSeedTests: XCTestCase {
    func testSeedsAnExplorerWithMasteredFactsAndAStreak() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let now = Date(timeIntervalSince1970: 1_791_331_200)
        var config = AppConfiguration()
        config.seedExplorers = [.init(name: "Ava", avatar: .girl)]
        config.masteredPlaces = ["country-fra"]
        config.pastStreakDays = 3
        let profiles = ProfileStore(store: InMemoryStore())
        AppModel.seed(profiles, from: config, now: now, calendar: calendar)
        XCTAssertEqual(profiles.activeProfile?.name, "Ava")
        XCTAssertEqual(profiles.activeProgress.masteredCount, Place.expectedFactCount)
        let streak = StreakCalculator.summary(activeDays: profiles.activeProgress.activeDays, today: now, calendar: calendar)
        XCTAssertEqual(streak.current, 3, "three days before today, not yet today")
        XCTAssertFalse(streak.isActiveToday)
    }

    func testSeveralSeededExplorersStartOnThePicker() {
        var config = AppConfiguration()
        config.seedExplorers = [.init(name: "Ava", avatar: .girl), .init(name: "Leo", avatar: .boy)]
        let profiles = ProfileStore(store: InMemoryStore())
        AppModel.seed(profiles, from: config)
        XCTAssertEqual(profiles.profiles.count, 2)
        XCTAssertNil(profiles.activeProfile)
    }

    func testNoSeedsDoesNothing() {
        let profiles = ProfileStore(store: InMemoryStore())
        AppModel.seed(profiles, from: AppConfiguration())
        XCTAssertTrue(profiles.profiles.isEmpty)
    }
}

@MainActor
final class AppSettingsTests: XCTestCase {
    func testDefaults() {
        let settings = AppSettings(store: InMemoryStore())
        XCTAssertEqual(settings.voiceId, VoiceCatalog.defaultVoiceId)
        XCTAssertEqual(settings.voiceSpeed, VoiceSettings.default.speed)
        XCTAssertTrue(settings.autoRead)
    }

    func testChangesPersistToTheStore() {
        let store = InMemoryStore()
        let settings = AppSettings(store: store)
        settings.voiceId = "narrator.bedtime"
        settings.voiceSpeed = 0.9
        settings.autoRead = false
        let reloaded = AppSettings(store: store)
        XCTAssertEqual(reloaded.voiceId, "narrator.bedtime")
        XCTAssertEqual(reloaded.voiceSpeed, 0.9)
        XCTAssertFalse(reloaded.autoRead)
        XCTAssertEqual(reloaded.voiceSettings, VoiceSettings(voiceId: "narrator.bedtime", speed: 0.9))
    }

    func testSystemVoiceSettingsFromOlderVersionsAreRemoved() {
        let store = InMemoryStore()
        store.set("com.apple.voice.premium.en-US.Zoe", forKey: "settings.voiceIdentifier")
        store.set(0.55, forKey: "settings.speechRate")
        let settings = AppSettings(store: store)
        XCTAssertNil(store.string(forKey: "settings.voiceIdentifier"))
        XCTAssertNil(store.double(forKey: "settings.speechRate"))
        XCTAssertEqual(settings.voiceSpeed, 1.0, "the old AVSpeech rate scale is not reused as a speed")
    }

    func testVoiceEngineDefaultsToAutomaticAndPersists() {
        let store = InMemoryStore()
        let settings = AppSettings(store: store)
        XCTAssertEqual(settings.voiceEngine, .automatic)
        XCTAssertFalse(settings.naturalVoiceTooSlow)
        settings.voiceEngine = .system
        settings.naturalVoiceTooSlow = true
        let reloaded = AppSettings(store: store)
        XCTAssertEqual(reloaded.voiceEngine, .system)
        XCTAssertTrue(reloaded.naturalVoiceTooSlow)

        store.set("robot", forKey: AppSettings.Keys.voiceEngine)
        XCTAssertEqual(AppSettings(store: store).voiceEngine, .automatic, "unknown values fall back to Automatic")
    }

    func testSpeedIsClampedToTheSliderRange() {
        XCTAssertEqual(VoiceSettings(voiceId: "x", speed: 3).clampedSpeed, VoiceSettings.maximumSpeed)
        XCTAssertEqual(VoiceSettings(voiceId: "x", speed: 0.1).clampedSpeed, VoiceSettings.minimumSpeed)
        XCTAssertEqual(VoiceSettings.default.clampedSpeed, 1.0)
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
