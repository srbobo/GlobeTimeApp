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
    let configuration: AppConfiguration
    let settings: AppSettings
    let profiles: ProfileStore
    let familyVoices: FamilyVoiceStore
    let speaker: SpeechSpeaking
    /// The real voice; nil under tests, which use a silent speaker.
    let voice: ChatterboxSpeaker?
    private let store: KeyValueStoring

    init(configuration: AppConfiguration = .current) {
        self.configuration = configuration
        let store: KeyValueStoring = configuration.isUITesting ? InMemoryStore() : UserDefaultsStore()
        self.store = store
        settings = AppSettings(store: store)
        profiles = ProfileStore(store: store)
        let voicesDirectory = configuration.usesSilentSpeech
            ? FileManager.default.temporaryDirectory.appendingPathComponent("FamilyVoices-\(UUID().uuidString)")
            : FamilyVoiceStore.defaultDirectory()
        let familyVoices = FamilyVoiceStore(store: store, directory: voicesDirectory)
        self.familyVoices = familyVoices
        if configuration.usesSilentSpeech {
            voice = nil
            speaker = SilentSpeaker()
        } else {
            let voice = ChatterboxSpeaker(synthesizer: ChatterboxEngine(), output: SpeechAudioPlayer(),
                                          cache: SpeechAudioCache()) { [weak familyVoices] voiceId in
                AppModel.resolve(voiceId: voiceId, familyVoices: familyVoices)
            }
            self.voice = voice
            speaker = voice
        }
        AppModel.seed(profiles, from: configuration)
    }

    /// Every voice the Settings picker offers.
    var voiceChoices: [VoiceChoice] {
        VoiceCatalog.choices(family: familyVoices.voices)
    }

    var voiceStatus: VoiceEngineStatus {
        voice?.status ?? .ready
    }

    static func resolve(voiceId: String, familyVoices: FamilyVoiceStore?) -> ChatterboxSpeaker.ResolvedVoice {
        let choice = VoiceCatalog.choice(id: voiceId, family: familyVoices?.voices ?? [])
        switch choice.source {
        case .narrator:
            return ChatterboxSpeaker.ResolvedVoice(conds: nil, cacheKey: "narrator", tone: choice.tone)
        case .family(let id):
            return ChatterboxSpeaker.ResolvedVoice(conds: familyVoices?.condsURL(for: id), cacheKey: id.uuidString,
                                                   tone: choice.tone)
        }
    }

    /// Clones a grown-up's reading into a new family voice and selects it.
    func addFamilyVoice(name: String, recording: URL, seconds: Double) async throws -> FamilyVoice? {
        let conds = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-conds.safetensors")
        defer { try? FileManager.default.removeItem(at: conds) }
        try await voice?.cloneVoice(from: recording, to: conds)
        guard let added = try familyVoices.add(name: name, condsFile: conds, recordingSeconds: seconds) else { return nil }
        settings.voiceId = VoiceCatalog.familyChoice(for: added).id
        return added
    }

    func deleteFamilyVoice(id: UUID) {
        if settings.voiceId == VoiceCatalog.familyPrefix + id.uuidString {
            settings.voiceId = VoiceCatalog.defaultVoiceId
        }
        familyVoices.delete(id: id)
        voice?.forgetAudio(cacheKey: id.uuidString)
    }

    /// Texture size: sharper on iPad, lighter on iPhone.
    static var textureWidth: Int {
        UIDevice.current.userInterfaceIdiom == .pad ? 4096 : 2048
    }

    func load() async {
        guard case .loading = state else { return }
        do {
            let (atlas, overviews) = try await Task.detached(priority: .userInitiated) {
                (try WorldAtlas.load(from: .main), try CountryOverviewBook.load(from: .main))
            }.value
            let width = AppModel.textureWidth
            let bitmap = try await Task.detached(priority: .userInitiated) {
                try GlobeTextureRenderer.render(atlas: atlas, width: width)
            }.value

            let scene = GlobeScene(texture: bitmap.makeCGImage())
            let seed = configuration.randomSeed ?? (configuration.isUITesting ? 42 : nil)
            let globeGenerator: any RandomNumberGenerator = seed.map { SeededRandomNumberGenerator(seed: $0) }
                ?? SystemRandomNumberGenerator()
            let factGenerator: any RandomNumberGenerator = seed.map { SeededRandomNumberGenerator(seed: $0 &+ 1) }
                ?? SystemRandomNumberGenerator()
            let globe = GlobeController(scene: scene, initialCenter: configuration.initialCenter, generator: globeGenerator)
            let session = GameSession(resolver: LandingResolver(atlas: atlas), facts: BundleFactRepository(), speaker: speaker,
                                      settings: settings, profiles: profiles, store: store, overviews: overviews,
                                      generator: factGenerator)
            AppModel.wire(session: session, globe: globe)
            state = .ready(session: session, globe: globe)
            await voice?.prepare()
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

    /// Creates the explorers and progress requested by UI-test launch arguments.
    static func seed(_ profiles: ProfileStore, from configuration: AppConfiguration, now: Date = Date(),
                     calendar: Calendar = .current) {
        let created = configuration.seedExplorers.compactMap {
            profiles.createProfile(name: $0.name, avatar: $0.avatar, readingLevel: $0.readingLevel)
        }
        guard let first = created.first else { return }
        profiles.select(first.id)
        profiles.updateActiveProgress { progress in
            for placeId in configuration.masteredPlaces {
                for index in 0..<Place.expectedFactCount {
                    progress.factViews[FactRef(placeId: placeId, index: index).key] = ExplorerProgress.masteryViews
                }
            }
            for daysAgo in stride(from: configuration.pastStreakDays, through: 1, by: -1) {
                progress.recordActivity(dayKey: DayKey.key(daysBefore: daysAgo, date: now, calendar: calendar))
            }
        }
        // Several seeded explorers start on the picker, like a real launch.
        if created.count > 1 { profiles.signOut() }
    }
}
