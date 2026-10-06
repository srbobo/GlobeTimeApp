import Foundation

/// Raw vertex data for a UV sphere whose texture mapping follows `SphereMath`.
/// Pure data so it can be unit tested without SceneKit.
struct SphereMesh: Sendable {
    let positions: [SIMD3<Float>]
    let normals: [SIMD3<Float>]
    let textureCoordinates: [SIMD2<Float>]
    let indices: [UInt32]

    /// - Parameters:
    ///   - radius: sphere radius in scene units.
    ///   - segments: longitudinal slices (around the equator).
    ///   - rings: latitudinal stacks (pole to pole).
    init(radius: Float, segments: Int, rings: Int) {
        let segments = max(3, segments)
        let rings = max(2, rings)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        positions.reserveCapacity((segments + 1) * (rings + 1))

        for ring in 0...rings {
            let latitude = 90 - 180 * Double(ring) / Double(rings)
            for segment in 0...segments {
                let longitude = -180 + 360 * Double(segment) / Double(segments)
                let unit = SphereMath.unitVector(latitude: latitude, longitude: longitude)
                let normal = SIMD3<Float>(Float(unit.x), Float(unit.y), Float(unit.z))
                normals.append(normal)
                positions.append(normal * radius)
                let uv = SphereMath.textureCoordinate(latitude: latitude, longitude: longitude)
                uvs.append(SIMD2(Float(uv.x), Float(uv.y)))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity(segments * rings * 6)
        let stride = UInt32(segments + 1)
        for ring in 0..<rings {
            for segment in 0..<segments {
                let a = UInt32(ring) * stride + UInt32(segment)
                let b = a + stride
                // Counter-clockwise when viewed from outside.
                indices += [a, b, a + 1]
                indices += [a + 1, b, b + 1]
            }
        }

        self.positions = positions
        self.normals = normals
        self.textureCoordinates = uvs
        self.indices = indices
    }
}
