import SceneKit
import UIKit

/// Builds and owns the SceneKit scene: a pastel globe on a tilting stand, a
/// camera, soft lights, and a bouncy pin.
@MainActor
final class GlobeScene {
    static let radius: Float = 1.0
    static let cameraDistance: Float = 3.4
    static let fieldOfView: CGFloat = 36
    /// How far the stand may lean toward or away from the viewer.
    static let maxTilt = 62.0 * Double.pi / 180

    let scene = SCNScene()
    let cameraNode = SCNNode()
    /// Rotates about X: leaning the globe's axis toward the viewer.
    let tiltNode = SCNNode()
    /// Rotates about Y and carries the sphere geometry.
    let globeNode = SCNNode()
    private(set) var pinNode: SCNNode?

    var spinAngle: Double = 0 {
        didSet { globeNode.eulerAngles.y = Float(spinAngle) }
    }

    var tilt: Double = 0 {
        didSet { tiltNode.eulerAngles.x = Float(tilt) }
    }

    init(texture: CGImage?) {
        scene.background.contents = UIColor.clear

        let mesh = SphereMesh(radius: GlobeScene.radius, segments: 128, rings: 64)
        globeNode.geometry = GlobeScene.makeGeometry(mesh: mesh, texture: texture)
        globeNode.name = "globe"
        tiltNode.addChildNode(globeNode)
        scene.rootNode.addChildNode(tiltNode)

        let camera = SCNCamera()
        camera.fieldOfView = GlobeScene.fieldOfView
        camera.zNear = 0.1
        camera.zFar = 20
        camera.projectionDirection = .vertical
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, GlobeScene.cameraDistance)
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 850
        ambient.light?.color = UIColor(white: 1, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 420
        sun.light?.color = UIColor(red: 1, green: 0.98, blue: 0.94, alpha: 1)
        sun.eulerAngles = SCNVector3(-0.5, -0.6, 0)
        scene.rootNode.addChildNode(sun)
    }

    /// Keeps the globe filling the shorter side of the view on any device or orientation.
    func fit(to size: CGSize) {
        cameraNode.camera?.projectionDirection = size.width < size.height ? .horizontal : .vertical
    }

    // MARK: - Hit testing

    /// The geographic coordinate under a screen point, by intersecting the touch ray with the
    /// sphere analytically (SceneKit's mesh hit test can miss when a ray grazes a triangle edge).
    func coordinate(at point: CGPoint, in view: SCNView) -> GeoCoordinate? {
        let nearWorld = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let farWorld = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let nearLocal = globeNode.convertPosition(nearWorld, from: nil)
        let farLocal = globeNode.convertPosition(farWorld, from: nil)
        let origin = SIMD3(Double(nearLocal.x), Double(nearLocal.y), Double(nearLocal.z))
        let target = SIMD3(Double(farLocal.x), Double(farLocal.y), Double(farLocal.z))
        guard let hit = SphereMath.raySphereIntersection(origin: origin, direction: target - origin,
                                                         radius: Double(GlobeScene.radius)) else {
            return nil
        }
        return SphereMath.coordinate(fromUnitVector: hit)
    }

    /// On-screen radius of the globe in points, used to turn finger motion into rotation.
    func globeRadiusInPoints(in view: SCNView) -> Double {
        let center = view.projectPoint(SCNVector3(0, 0, 0))
        let edge = view.projectPoint(SCNVector3(GlobeScene.radius, 0, 0))
        let radius = Double(hypot(edge.x - center.x, edge.y - center.y))
        return radius > 1 ? radius : Double(min(view.bounds.width, view.bounds.height) / 2)
    }

    // MARK: - Pin

    func showPin(at coordinate: GeoCoordinate, animated: Bool) {
        hidePin()
        let unit = SphereMath.unitVector(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let normal = SIMD3<Float>(Float(unit.x), Float(unit.y), Float(unit.z))
        let pin = GlobeScene.makePin()
        pin.simdOrientation = GlobeScene.orientation(alignedWith: normal)
        let rest = normal * GlobeScene.radius
        globeNode.addChildNode(pin)
        pinNode = pin

        guard animated else {
            pin.simdPosition = rest
            return
        }
        pin.simdPosition = normal * (GlobeScene.radius + 0.45)
        pin.scale = SCNVector3(0.2, 0.2, 0.2)
        let drop = SCNAction.move(to: SCNVector3(rest.x, rest.y, rest.z), duration: 0.32)
        drop.timingMode = .easeIn
        let grow = SCNAction.scale(to: 1.25, duration: 0.32)
        let settle = SCNAction.scale(to: 1.0, duration: 0.14)
        settle.timingMode = .easeOut
        pin.runAction(.sequence([.group([drop, grow]), settle]))

        if let ring = pin.childNode(withName: "ring", recursively: false) {
            ring.opacity = 0
            let pulse = SCNAction.sequence([
                .wait(duration: 0.3),
                .fadeOpacity(to: 0.9, duration: 0.01),
                .group([.scale(to: 4.5, duration: 0.7), .fadeOut(duration: 0.7)]),
            ])
            ring.runAction(pulse)
        }
    }

    func hidePin() {
        pinNode?.removeAllActions()
        pinNode?.removeFromParentNode()
        pinNode = nil
    }

    // MARK: - Animation

    /// Turns the globe so `coordinate` faces the camera, returning the final spin and tilt angles.
    func animateToFace(_ coordinate: GeoCoordinate, duration: TimeInterval,
                       completion: (@MainActor @Sendable () -> Void)? = nil) -> (spin: Double, tilt: Double) {
        let targetSpin = GlobePhysics.wrap(SphereMath.spinAngle(facingLongitude: coordinate.longitude))
        let targetTilt = SphereMath.tiltAngle(facingLatitude: coordinate.latitude, maxTilt: GlobeScene.maxTilt)
        let unwrappedSpin = spinAngle + SphereMath.shortestRotation(from: spinAngle, to: targetSpin)

        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        if let completion {
            SCNTransaction.completionBlock = {
                Task { @MainActor in completion() }
            }
        }
        globeNode.eulerAngles.y = Float(unwrappedSpin)
        tiltNode.eulerAngles.x = Float(targetTilt)
        SCNTransaction.commit()

        // Keep the model in sync without triggering a second (implicit) animation.
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        spinAngle = targetSpin
        tilt = targetTilt
        SCNTransaction.commit()
        return (targetSpin, targetTilt)
    }

    // MARK: - Factories

    static func makeGeometry(mesh: SphereMesh, texture: CGImage?) -> SCNGeometry {
        let vertexSource = SCNGeometrySource(vertices: mesh.positions.map { SCNVector3($0.x, $0.y, $0.z) })
        let normalSource = SCNGeometrySource(normals: mesh.normals.map { SCNVector3($0.x, $0.y, $0.z) })
        let uvSource = SCNGeometrySource(textureCoordinates: mesh.textureCoordinates.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) })
        let indexData = mesh.indices.withUnsafeBufferPointer { Data(buffer: $0) }
        let element = SCNGeometryElement(data: indexData, primitiveType: .triangles,
                                         primitiveCount: mesh.indices.count / 3, bytesPerIndex: MemoryLayout<UInt32>.size)
        let geometry = SCNGeometry(sources: [vertexSource, normalSource, uvSource], elements: [element])

        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.diffuse.contents = texture ?? UIColor(red: 0.73, green: 0.89, blue: 0.96, alpha: 1)
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .clamp
        material.diffuse.mipFilter = .linear
        material.diffuse.magnificationFilter = .linear
        material.isDoubleSided = false
        geometry.materials = [material]
        return geometry
    }

    static func makePin() -> SCNNode {
        let pin = SCNNode()
        pin.name = "pin"

        let needle = SCNNode(geometry: SCNCylinder(radius: 0.008, height: 0.11))
        needle.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 0.29, green: 0.23, blue: 0.36, alpha: 1)
        needle.position = SCNVector3(0, 0.055, 0)
        pin.addChildNode(needle)

        let head = SCNNode(geometry: SCNSphere(radius: 0.045))
        head.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 1.0, green: 0.56, blue: 0.64, alpha: 1)
        head.geometry?.firstMaterial?.specular.contents = UIColor.white
        head.position = SCNVector3(0, 0.13, 0)
        pin.addChildNode(head)

        let shine = SCNNode(geometry: SCNSphere(radius: 0.012))
        shine.geometry?.firstMaterial?.diffuse.contents = UIColor(white: 1, alpha: 0.95)
        shine.geometry?.firstMaterial?.lightingModel = .constant
        shine.position = SCNVector3(-0.018, 0.155, 0.03)
        pin.addChildNode(shine)

        let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.05, pipeRadius: 0.006))
        ring.name = "ring"
        ring.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 1.0, green: 0.56, blue: 0.64, alpha: 1)
        ring.geometry?.firstMaterial?.lightingModel = .constant
        ring.position = SCNVector3(0, 0.003, 0)
        pin.addChildNode(ring)
        return pin
    }

    /// Quaternion rotating +Y onto `normal`.
    static func orientation(alignedWith normal: SIMD3<Float>) -> simd_quatf {
        let up = SIMD3<Float>(0, 1, 0)
        let dot = simd_dot(up, normal)
        if dot > 0.9999 { return simd_quatf(angle: 0, axis: up) }
        if dot < -0.9999 { return simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0)) }
        return simd_quatf(from: up, to: simd_normalize(normal))
    }
}
