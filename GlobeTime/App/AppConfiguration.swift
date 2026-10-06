import Foundation

/// Launch-time options, mostly for deterministic UI tests.
///
/// Arguments:
/// - `-uiTesting`                 silent speech, in-memory storage, seeded randomness
/// - `-initialLatitude <deg>`     latitude at the center of the globe on launch
/// - `-initialLongitude <deg>`    longitude at the center of the globe on launch
/// - `-randomSeed <n>`            seed for fact selection and the Spin button
struct AppConfiguration: Equatable, Sendable {
    var isUITesting = false
    /// Central United States, so the family sees home first.
    var initialCenter = GeoCoordinate(latitude: 35, longitude: -95)
    var randomSeed: UInt64?

    static func parse(arguments: [String]) -> AppConfiguration {
        var config = AppConfiguration()
        var latitude = config.initialCenter.latitude
        var longitude = config.initialCenter.longitude
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            let next = index + 1 < arguments.count ? arguments[index + 1] : nil
            switch argument {
            case "-uiTesting":
                config.isUITesting = true
            case "-initialLatitude":
                if let value = next.flatMap(Double.init) { latitude = value; index += 1 }
            case "-initialLongitude":
                if let value = next.flatMap(Double.init) { longitude = value; index += 1 }
            case "-randomSeed":
                if let value = next.flatMap(UInt64.init) { config.randomSeed = value; index += 1 }
            default:
                break
            }
            index += 1
        }
        config.initialCenter = GeoCoordinate(latitude: latitude, longitude: longitude)
        return config
    }

    static let current = AppConfiguration.parse(arguments: ProcessInfo.processInfo.arguments)
}
