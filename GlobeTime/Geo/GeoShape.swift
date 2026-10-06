import Foundation

/// Axis-aligned bounding box in degrees (x = longitude, y = latitude).
struct GeoBoundingBox: Hashable, Sendable {
    let minX: Double
    let minY: Double
    let maxX: Double
    let maxY: Double

    init(points: [SIMD2<Double>]) {
        var minX = Double.infinity, minY = Double.infinity
        var maxX = -Double.infinity, maxY = -Double.infinity
        for point in points {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    init(union boxes: [GeoBoundingBox]) {
        minX = boxes.map(\.minX).min() ?? 0
        minY = boxes.map(\.minY).min() ?? 0
        maxX = boxes.map(\.maxX).max() ?? 0
        maxY = boxes.map(\.maxY).max() ?? 0
    }

    func contains(_ point: SIMD2<Double>) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }
}

/// A closed ring of (longitude, latitude) vertices.
struct GeoRing: Hashable, Sendable {
    let points: [SIMD2<Double>]
    let boundingBox: GeoBoundingBox

    init(points: [SIMD2<Double>]) {
        self.points = points
        self.boundingBox = GeoBoundingBox(points: points)
    }

    /// Even-odd ray casting test.
    func contains(_ point: SIMD2<Double>) -> Bool {
        guard boundingBox.contains(point), points.count >= 3 else { return false }
        var inside = false
        var j = points.count - 1
        for i in 0..<points.count {
            let pi = points[i]
            let pj = points[j]
            if (pi.y > point.y) != (pj.y > point.y) {
                let xCross = (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x
                if point.x < xCross {
                    inside.toggle()
                }
            }
            j = i
        }
        return inside
    }

    /// Average of the vertices; good enough to nudge a coastal point inland.
    var centroid: SIMD2<Double> {
        guard !points.isEmpty else { return .zero }
        let sum = points.reduce(SIMD2<Double>.zero, +)
        return sum / Double(points.count)
    }
}

/// One polygon: an outer ring and optional holes.
struct GeoPolygon: Hashable, Sendable {
    let outer: GeoRing
    let holes: [GeoRing]

    func contains(_ point: SIMD2<Double>) -> Bool {
        guard outer.contains(point) else { return false }
        return !holes.contains { $0.contains(point) }
    }
}

/// A (multi)polygon region such as a country or a sea.
struct GeoShape: Hashable, Sendable {
    let polygons: [GeoPolygon]
    let boundingBox: GeoBoundingBox

    init(polygons: [GeoPolygon]) {
        self.polygons = polygons
        self.boundingBox = GeoBoundingBox(union: polygons.map(\.outer.boundingBox))
    }

    func contains(_ coordinate: GeoCoordinate) -> Bool {
        let point = SIMD2(coordinate.longitude, coordinate.latitude)
        guard boundingBox.contains(point) else { return false }
        return polygons.contains { $0.contains(point) }
    }

    /// Every outer-ring vertex, used for nearest-coast searches.
    var outerVertices: [SIMD2<Double>] {
        polygons.flatMap(\.outer.points)
    }
}
