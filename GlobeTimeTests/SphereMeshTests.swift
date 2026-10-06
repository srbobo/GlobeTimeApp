import XCTest
@testable import GlobeTime

final class SphereMeshTests: XCTestCase {
    func testVertexAndIndexCounts() {
        let mesh = SphereMesh(radius: 1, segments: 8, rings: 4)
        XCTAssertEqual(mesh.positions.count, 9 * 5)
        XCTAssertEqual(mesh.normals.count, mesh.positions.count)
        XCTAssertEqual(mesh.textureCoordinates.count, mesh.positions.count)
        XCTAssertEqual(mesh.indices.count, 8 * 4 * 6)
    }

    func testIndicesStayInRange() {
        let mesh = SphereMesh(radius: 1, segments: 12, rings: 6)
        let maxIndex = mesh.indices.max() ?? 0
        XCTAssertLessThan(Int(maxIndex), mesh.positions.count)
    }

    func testPositionsLieOnSphereAndNormalsAreUnit() {
        let mesh = SphereMesh(radius: 2.5, segments: 16, rings: 8)
        for (position, normal) in zip(mesh.positions, mesh.normals) {
            XCTAssertEqual(sqrt((position * position).sum()), 2.5, accuracy: 1e-4)
            XCTAssertEqual(sqrt((normal * normal).sum()), 1, accuracy: 1e-4)
        }
    }

    func testTextureCoordinatesCoverTheWholeImage() {
        let mesh = SphereMesh(radius: 1, segments: 16, rings: 8)
        let us = mesh.textureCoordinates.map(\.x)
        let vs = mesh.textureCoordinates.map(\.y)
        XCTAssertEqual(us.min() ?? 1, 0, accuracy: 1e-6)
        XCTAssertEqual(us.max() ?? 0, 1, accuracy: 1e-6)
        XCTAssertEqual(vs.min() ?? 1, 0, accuracy: 1e-6)
        XCTAssertEqual(vs.max() ?? 0, 1, accuracy: 1e-6)
        // First vertex is the north pole at the texture's top-left.
        XCTAssertEqual(mesh.positions[0].y, 1, accuracy: 1e-6)
        XCTAssertEqual(mesh.textureCoordinates[0].y, 0, accuracy: 1e-6)
    }

    func testDegenerateParametersAreClampedToAValidMesh() {
        let mesh = SphereMesh(radius: 1, segments: 1, rings: 1)
        XCTAssertEqual(mesh.positions.count, 4 * 3)
        XCTAssertFalse(mesh.indices.isEmpty)
    }

    func testTrianglesWindCounterClockwiseFromOutside() {
        // The normal of each triangle should point away from the center (dot product with centroid > 0).
        let mesh = SphereMesh(radius: 1, segments: 10, rings: 5)
        var outward = 0
        var total = 0
        for triangle in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = mesh.positions[Int(mesh.indices[triangle])]
            let b = mesh.positions[Int(mesh.indices[triangle + 1])]
            let c = mesh.positions[Int(mesh.indices[triangle + 2])]
            let ab = b - a
            let ac = c - a
            let normal = SIMD3<Float>(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x)
            let centroid = (a + b + c) / 3
            let dot = (normal * centroid).sum()
            if abs(dot) > 1e-7 {
                total += 1
                if dot > 0 { outward += 1 }
            }
        }
        XCTAssertEqual(outward, total, "all non-degenerate triangles should face outward")
    }
}
