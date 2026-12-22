import Foundation

/// Launch-time options, mostly for deterministic UI tests.
///
/// Arguments:
/// - `-uiTesting`                 silent speech, in-memory storage, seeded randomness
/// - `-initialLatitude <deg>`     latitude at the center of the globe on launch
/// - `-initialLongitude <deg>`    longitude at the center of the globe on launch
/// - `-randomSeed <n>`            seed for fact selection and the Spin button
/// - `-explorer <Name:boy|girl[:level]>`  create an explorer at launch, optionally with a reading level (repeatable)
/// - `-masteredPlace <place-id>`  mark every fact of a place as seen 3 times for the first seeded explorer (repeatable)
/// - `-pastStreakDays <n>`        mark the n days before today as played for the first seeded explorer
/// - `-voiceMemoryGB <n>`         judge the natural voice as if this device had n GB of memory
/// - `-deviceConditions <lowPower|hot>`  pretend Low Power Mode is on, or the device is hot
/// - `-accessibleMode`            start with accessible mode on (button spins, the globe ignores touches)
/// - `-reduceMotion`              act as if Reduce Motion were on (the simulator can't toggle it from a test)
struct AppConfiguration: Equatable, Sendable {
    struct SeedExplorer: Equatable, Sendable {
        let name: String
        let avatar: AvatarKind
        var readingLevel = ExplorerProfile.defaultReadingLevel
    }

    var isUITesting = false
    /// True when the app is only hosting unit tests, so it should not load the voice.
    var isUnitTestHost = false
    /// Central United States, so the family sees home first.
    var initialCenter = GeoCoordinate(latitude: 35, longitude: -95)
    var randomSeed: UInt64?
    var seedExplorers: [SeedExplorer] = []
    var masteredPlaces: [String] = []
    var pastStreakDays = 0
    /// Pretend memory size for the voice capability check (UI tests of small devices).
    var simulatedMemoryGigabytes: Int?
    /// Pretend power and heat conditions (UI tests).
    var simulatedConditions: DeviceConditions?
    /// Treat Reduce Motion as on, whatever the system setting says (UI tests).
    var reducesMotion = false
    /// Turn accessible mode on at launch (UI tests).
    var accessibleMode = false

    static func parse(arguments: [String]) -> AppConfiguration {
        var config = AppConfiguration()
        var latitude = config.initialCenter.latitude
        var longitude = config.initialCenter.longitude
        var index = 0
        while index < arguments.count {
            let next = index + 1 < arguments.count ? arguments[index + 1] : nil
            if config.apply(flag: arguments[index], value: next, latitude: &latitude, longitude: &longitude) {
                index += 1
            }
            index += 1
        }
        config.initialCenter = GeoCoordinate(latitude: latitude, longitude: longitude)
        return config
    }

    /// Applies one flag. Returns true when it consumed `value`.
    private mutating func apply(flag: String, value: String?, latitude: inout Double, longitude: inout Double) -> Bool {
        switch flag {
        case "-uiTesting":
            isUITesting = true
            return false
        case "-accessibleMode":
            accessibleMode = true
            return false
        case "-reduceMotion":
            reducesMotion = true
            return false
        case "-initialLatitude":
            guard let parsed = value.flatMap(Double.init) else { return false }
            latitude = parsed
        case "-initialLongitude":
            guard let parsed = value.flatMap(Double.init) else { return false }
            longitude = parsed
        case "-randomSeed":
            guard let parsed = value.flatMap(UInt64.init) else { return false }
            randomSeed = parsed
        case "-explorer":
            guard let seed = value.flatMap(SeedExplorer.init(argument:)) else { return false }
            seedExplorers.append(seed)
        case "-masteredPlace":
            guard let placeId = value, !placeId.hasPrefix("-") else { return false }
            masteredPlaces.append(placeId)
        case "-pastStreakDays":
            guard let parsed = value.flatMap(Int.init), parsed >= 0 else { return false }
            pastStreakDays = parsed
        case "-voiceMemoryGB":
            guard let parsed = value.flatMap(Int.init), parsed > 0 else { return false }
            simulatedMemoryGigabytes = parsed
        case "-deviceConditions":
            switch value {
            case "lowPower": simulatedConditions = DeviceConditions(isLowPowerMode: true)
            case "hot": simulatedConditions = DeviceConditions(thermalState: .serious)
            default: return false
            }
        default:
            return false
        }
        return true
    }

    /// Tests never load the 750 MB voice model; they use a silent speaker.
    var usesSilentSpeech: Bool { isUITesting || isUnitTestHost }

    static let current: AppConfiguration = {
        var config = AppConfiguration.parse(arguments: ProcessInfo.processInfo.arguments)
        config.isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        return config
    }()
}

extension AppConfiguration.SeedExplorer {
    /// Parses "Ava:girl" or "Ava:girl:starter".
    init?(argument: String) {
        let parts = argument.split(separator: ":", maxSplits: 2).map(String.init)
        guard parts.count >= 2, let avatar = AvatarKind(rawValue: parts[1].lowercased()),
              let name = ExplorerProfile.cleanedName(parts[0]) else { return nil }
        var readingLevel = ExplorerProfile.defaultReadingLevel
        if parts.count == 3 {
            guard let level = ReadingLevel(rawValue: parts[2].lowercased()) else { return nil }
            readingLevel = level
        }
        self.init(name: name, avatar: avatar, readingLevel: readingLevel)
    }
}
