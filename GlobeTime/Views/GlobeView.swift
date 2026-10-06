import SceneKit
import SwiftUI

/// SwiftUI wrapper around the SceneKit globe.
struct GlobeView: UIViewRepresentable {
    let controller: GlobeController

    func makeUIView(context: Context) -> GlobeSceneView {
        let view = GlobeSceneView(frame: .zero, options: nil)
        view.scene = controller.scene.scene
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.allowsCameraControl = false
        view.isMultipleTouchEnabled = false
        view.controller = controller
        view.isAccessibilityElement = true
        view.accessibilityIdentifier = "globe.view"
        view.accessibilityLabel = "Globe"
        view.accessibilityHint = "Swipe to spin. Touch to stop and drop the pin."
        controller.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: GlobeSceneView, context: Context) {}

    static func dismantleUIView(_ uiView: GlobeSceneView, coordinator: ()) {
        uiView.controller?.detach()
    }
}

/// SCNView subclass that forwards raw touches to the controller.
final class GlobeSceneView: SCNView {
    weak var controller: GlobeController?
    private var activeTouch: UITouch?

    override func layoutSubviews() {
        super.layoutSubviews()
        controller?.viewDidLayout(size: bounds.size)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let touch = touches.first else { return }
        activeTouch = touch
        controller?.touchBegan(at: touch.location(in: self), time: touch.timestamp)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        controller?.touchMoved(to: touch.location(in: self), time: touch.timestamp)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        activeTouch = nil
        controller?.touchEnded(at: touch.location(in: self), time: touch.timestamp)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        activeTouch = nil
        controller?.touchCancelled()
    }
}
