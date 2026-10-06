import Foundation

/// A point on Earth in degrees. Latitude is clamped to [-90, 90] and longitude
/// is normalized to [-180, 180).
struct GeoCoordinate: Hashable, Codable, Sendable, CustomStringConvertible {
    let latitude: Double
    let longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = min(90, max(-90, latitude))
        self.longitude = GeoCoordinate.normalizedLongitude(longitude)
    }

    static func normalizedLongitude(_ longitude: Double) -> Double {
        guard longitude.isFinite else { return 0 }
        var value = longitude.truncatingRemainder(dividingBy: 360)
        if value >= 180 { value -= 360 }
        if value < -180 { value += 360 }
        return value
    }

    static let earthRadiusKilometers = 6371.0

    /// Great-circle distance using the haversine formula.
    func distanceKilometers(to other: GeoCoordinate) -> Double {
        let lat1 = latitude * .pi / 180
        let lat2 = other.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (other.longitude - longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
        return GeoCoordinate.earthRadiusKilometers * c
    }

    var description: String {
        String(format: "(%.3f, %.3f)", latitude, longitude)
    }
}
