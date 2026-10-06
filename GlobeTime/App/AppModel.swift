import Observation
import SwiftUI

/// Composition root: loads data, builds the globe and the game session, and wires them together.
@MainActor
@Observable
final class AppModel {
    enum State {
        case loading
        case failed(String)
        case ready(session: GameSession, globe: GlobeController)
    }

    private(set) var state: State = .loading
    private(set) var voices: [VoiceDescriptor] = []
    let configuration: AppConfiguration
    let settings: AppSettings
    let speaker: SpeechSpeaking
    private let store: KeyValueStoring

    init(configuration: AppConfiguration = .current) {
        self.configuration = configuration
        let store: KeyValueStoring = configuration.isUITesting ? InMemoryStore() : UserDefaultsStore()
        self.store = store
        settings = AppSettings(store: store)
        speaker = configuration.isUITesting ? SilentSpeaker() : AVSpeechSpeaker()
    }

    /// Texture size: sharper on iPad, lighter on iPhone.
    static var textureWidth: Int {
        UIDevice.current.userInterfaceIdiom == .pad ? 4096 : 2048
    }

    func load() async {
        guard case .loading = state else { return }
        do {
            let atlas = try await Task.detached(priority: .userInitiated) {
                try WorldAtlas.load(from: .main)
            }.value
            let width = AppModel.textureWidth
            let bitmap = try await Task.detached(priority: .userInitiated) {
                try GlobeTextureRenderer.render(atlas: atlas, width: width)
            }.value

            let scene = GlobeScene(texture: bitmap.makeCGImage())
            let seed = configuration.randomSeed ?? (configuration.isUITesting ? 42 : nil)
            let globeGenerator: any RandomNumberGenerator = seed.map { SeededRandomNumberGenerator(seed: $0) } ?? SystemRandomNumberGenerator()
            let factGenerator: any RandomNumberGenerator = seed.map { SeededRandomNumberGenerator(seed: $0 &+ 1) } ?? SystemRandomNumberGenerator()
            let globe = GlobeController(scene: scene, initialCenter: configuration.initialCenter, generator: globeGenerator)
            let session = GameSession(resolver: LandingResolver(atlas: atlas), facts: BundleFactRepository(), speaker: speaker,
                                      settings: settings, store: store, generator: factGenerator)
            AppModel.wire(session: session, globe: globe)
            voices = configuration.isUITesting ? [] : VoiceSelector.rankedVoices(from: AVSpeechSpeaker.installedVoices())
            state = .ready(session: session, globe: globe)
        } catch {
            state = .failed("Globe Time could not load its map. \(error.localizedDescription)")
        }
    }

    static func wire(session: GameSession, globe: GlobeController) {
        globe.onInteractionStarted = { [weak session, weak globe] in
            globe?.hidePin()
            session?.globeStartedSpinning()
        }
        globe.onRest = { [weak session] in
            session?.globeStoppedOnItsOwn()
        }
        globe.onLanding = { [weak session] coordinate in
            session?.land(at: coordinate)
        }
        session.onLanded = { [weak globe] landing in
            globe?.showPin(at: landing.coordinate)
            globe?.focus(on: landing.coordinate)
        }
        session.onReset = { [weak globe] in
            globe?.hidePin()
        }
    }
}
