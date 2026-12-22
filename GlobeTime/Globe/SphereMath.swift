import Foundation

/// Conversions between geographic coordinates, unit vectors on the globe mesh,
/// and equirectangular texture coordinates. This single source of truth keeps
/// the drawn map, the hit testing, and the pin placement consistent.
///
/// Conventions (globe node local space):
/// - +Y is north.
/// - Longitude 0° faces +Z (toward the camera when the globe is unrotated).
/// - Longitude increases toward +X (east appears on the right).
enum SphereMath {
    static func unitVector(latitude: Double, longitude: Double) -> SIMD3<Double> {
        let lat = latitude * .pi / 180
        let lon = longitude * .pi / 180
        return SIMD3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
    }

    static func coordinate(fromUnitVector vector: SIMD3<Double>) -> GeoCoordinate {
        let length = (vector * vector).sum().squareRoot()
        guard length > 0 else { return GeoCoordinate(latitude: 0, longitude: 0) }
        let v = vector / length
        let latitude = asin(max(-1, min(1, v.y))) * 180 / .pi
        let longitude = atan2(v.x, v.z) * 180 / .pi
        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    static func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        (a * b).sum()
    }

    /// Equirectangular texture coordinate; (0,0) is the top-left (north, 180°W).
    static func textureCoordinate(latitude: Double, longitude: Double) -> SIMD2<Double> {
        let u = (longitude + 180) / 360
        let v = (90 - latitude) / 180
        return SIMD2(min(1, max(0, u)), min(1, max(0, v)))
    }

    /// Pixel position in an equirectangular image of the given size.
    static func pixel(latitude: Double, longitude: Double, width: Int, height: Int) -> SIMD2<Double> {
        let uv = textureCoordinate(latitude: latitude, longitude: longitude)
        return SIMD2(uv.x * Double(width), uv.y * Double(height))
    }

    /// Spin angle (radians about +Y) that brings `longitude` to face the camera.
    static func spinAngle(facingLongitude longitude: Double) -> Double {
        -longitude * .pi / 180
    }

    /// The point `angularDistance` radians from `start` along `bearing` (radians clockwise from north),
    /// on a great circle. Longitude comes back in -180...180.
    static func destination(from start: GeoCoordinate, angularDistance: Double, bearing: Double) -> GeoCoordinate {
        let lat1 = start.latitude * .pi / 180
        let lon1 = start.longitude * .pi / 180
        let lat2 = asin(sin(lat1) * cos(angularDistance) + cos(lat1) * sin(angularDistance) * cos(bearing))
        let lon2 = lon1 + atan2(sin(bearing) * sin(angularDistance) * cos(lat1),
                                cos(angularDistance) - sin(lat1) * sin(lat2))
        var longitude = (lon2 * 180 / .pi).truncatingRemainder(dividingBy: 360)
        if longitude > 180 { longitude -= 360 }
        if longitude < -180 { longitude += 360 }
        return GeoCoordinate(latitude: lat2 * 180 / .pi, longitude: longitude)
    }

    /// Great-circle angle in radians between two coordinates.
    static func angularDistance(_ a: GeoCoordinate, _ b: GeoCoordinate) -> Double {
        let dotProduct = dot(unitVector(latitude: a.latitude, longitude: a.longitude),
                             unitVector(latitude: b.latitude, longitude: b.longitude))
        return acos(max(-1, min(1, dotProduct)))
    }

    /// Tilt angle (radians about +X) that brings `latitude` to the screen center.
    static func tiltAngle(facingLatitude latitude: Double, maxTilt: Double) -> Double {
        max(-maxTilt, min(maxTilt, latitude * .pi / 180))
    }

    /// Nearest intersection of a ray with a sphere centered at the origin, or nil when the ray misses.
    /// Analytic, so a touch exactly on a mesh edge can never fall between triangles.
    static func raySphereIntersection(origin: SIMD3<Double>, direction: SIMD3<Double>, radius: Double) -> SIMD3<Double>? {
        let lengthSquared = dot(direction, direction)
        guard lengthSquared > 0, radius > 0 else { return nil }
        let d = direction / lengthSquared.squareRoot()
        let b = dot(origin, d)
        let c = dot(origin, origin) - radius * radius
        let discriminant = b * b - c
        guard discriminant >= 0 else { return nil }
        let root = discriminant.squareRoot()
        let near = -b - root
        let far = -b + root
        let t: Double
        if near > 0 {
            t = near
        } else if far > 0 {
            t = far
        } else {
            return nil
        }
        return origin + d * t
    }

    /// Smallest signed difference between two angles, in (-π, π].
    static func shortestRotation(from: Double, to: Double) -> Double {
        var delta = (to - from).truncatingRemainder(dividingBy: 2 * .pi)
        if delta > .pi { delta -= 2 * .pi }
        if delta <= -.pi { delta += 2 * .pi }
        return delta
    }
}
