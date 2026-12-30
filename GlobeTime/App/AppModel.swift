import Observation
import OSLog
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
    /// The natural AI voice; nil under tests (silent speaker) and on devices that cannot run it.
    let voice: ChatterboxSpeaker?
    /// Why this device or build can never use the natural voice, if it can't.
    let hardwareLimitation: VoiceLimitation?
    /// Low Power Mode and heat, which come and go while the app runs.
    let conditions: DeviceConditionsMonitor
    private let store: KeyValueStoring
    private var speedMonitor = VoiceSpeedMonitor()
    private static let log = Logger(subsystem: "com.globetime.app", category: "voice")

    init(configuration: AppConfiguration = .current) {
        self.configuration = configuration
        let store: KeyValueStoring = configuration.isUITesting ? InMemoryStore() : UserDefaultsStore()
        self.store = store
        let settings = AppSettings(store: store)
        self.settings = settings
        profiles = ProfileStore(store: store)
        let voicesDirectory = configuration.usesSilentSpeech
            ? FileManager.default.temporaryDirectory.appendingPathComponent("FamilyVoices-\(UUID().uuidString)")
            : FamilyVoiceStore.defaultDirectory()
        let familyVoices = FamilyVoiceStore(store: store, directory: voicesDirectory)
        self.familyVoices = familyVoices
        let limitation = AppModel.hardwareLimitation(for: configuration)
        hardwareLimitation = limitation
        // Tests pin the conditions so a warm Mac or a laptop on battery can't change their results.
        let conditions = DeviceConditionsMonitor(
            fixed: configuration.simulatedConditions ?? (configuration.usesSilentSpeech ? .normal : nil))
        self.conditions = conditions
        if configuration.usesSilentSpeech {
            voice = nil
            speaker = SilentSpeaker()
        } else {
            // Devices that cannot run the natural voice never create it, so its models never load.
            let voice = limitation != nil ? nil : ChatterboxSpeaker(
                synthesizer: ChatterboxEngine(), output: SpeechAudioPlayer(), cache: SpeechAudioCache()
            ) { [weak familyVoices] voiceId in
                AppModel.resolve(voiceId: voiceId, familyVoices: familyVoices)
            }
            self.voice = voice
            let system = SystemSpeaker(language: AppLanguage.current)
            speaker = VoiceRouter(natural: voice, system: system) { [weak settings, weak voice, weak conditions] in
                guard let settings else { return .system }
                return AppModel.plan(settings: settings, hardware: limitation, voice: voice,
                                     conditions: conditions?.conditions ?? .normal).engine
            }
        }
        AppModel.seed(profiles, from: configuration)
        if configuration.accessibleMode { settings.accessibleMode = true }
        voice?.onSynthesized = { [weak self] audio, work in
            self?.recordVoiceSpeed(audioSeconds: audio, workSeconds: work)
        }
        // When Low Power Mode ends or the device cools, load the natural voice again if it's needed.
        conditions.onChange = { [weak self] _ in self?.prepareNaturalVoiceIfNeeded() }
    }

    // MARK: - Voice

    /// Which voice reads now, and why the natural one isn't (if it isn't).
    var voicePlan: VoicePlan {
        AppModel.plan(settings: settings, hardware: hardwareLimitation, voice: voice, conditions: conditions.conditions)
    }

    static func plan(settings: AppSettings, hardware: VoiceLimitation?, voice: ChatterboxSpeaker?,
                     conditions: DeviceConditions, language: AppLanguage = .current) -> VoicePlan {
        // The natural voice only speaks English, so other languages always read with Apple's voice.
        guard language.usesNaturalVoice else { return VoicePlan(engine: .system, limitation: nil) }
        var loadFailure: String?
        if case .failed(let message) = voice?.status { loadFailure = message }
        return VoiceCapability.plan(preference: settings.voiceEngine, hardware: hardware,
                                    measuredTooSlow: settings.naturalVoiceTooSlow, loadFailure: loadFailure,
                                    conditions: conditions)
    }

    static func hardwareLimitation(for configuration: AppConfiguration) -> VoiceLimitation? {
        if let gigabytes = configuration.simulatedMemoryGigabytes {
            let profile = VoiceDeviceProfile(physicalMemory: UInt64(gigabytes) * 1_073_741_824, isSimulator: false,
                                             hasVoiceModels: true)
            return VoiceCapability.hardwareLimitation(for: profile)
        }
        if configuration.usesSilentSpeech { return nil }
        let models = Bundle.main.url(forResource: ChatterboxEngine.bundleFolder, withExtension: nil)
        return VoiceCapability.hardwareLimitation(for: .current(modelDirectory: models))
    }

    /// Family voices are spoken only by the natural voice, so they are offered only while it reads.
    var availableFamilyVoices: [FamilyVoice] {
        voicePlan.engine == .natural ? familyVoices.voices : []
    }

    /// Every voice the Settings picker offers.
    var voiceChoices: [VoiceChoice] {
        VoiceCatalog.choices(family: availableFamilyVoices)
    }

    var selectedVoiceChoice: VoiceChoice {
        VoiceCatalog.choice(id: settings.voiceId, family: availableFamilyVoices)
    }

    var voiceStatus: VoiceEngineStatus {
        voice?.status ?? .ready
    }

    /// Whether this device can record and clone family voices.
    var canRecordFamilyVoices: Bool {
        voice != nil || (configuration.isUITesting && hardwareLimitation == nil)
    }

    func setVoiceEngine(_ preference: VoiceEnginePreference) {
        settings.voiceEngine = preference
        prepareNaturalVoiceIfNeeded()
    }

    /// Forgets a slow measurement or a failed load and gives the natural voice another try.
    func retryNaturalVoice() {
        settings.naturalVoiceTooSlow = false
        speedMonitor = VoiceSpeedMonitor()
        prepareNaturalVoiceIfNeeded()
    }

    private func prepareNaturalVoiceIfNeeded() {
        let automatic = settings.voiceEngine == .automatic
        guard let voice, settings.voiceEngine != .system,
              !(automatic && (settings.naturalVoiceTooSlow || conditions.conditions.shouldSavePower)) else { return }
        // A no-op while loading or ready; after a failed load it tries again.
        Task { await voice.prepare() }
    }

    func recordVoiceSpeed(audioSeconds: Double, workSeconds: Double) {
        // A throttled device (Low Power Mode, heat) would be judged slower than it really is.
        guard !conditions.conditions.shouldSavePower else { return }
        speedMonitor.record(audioSeconds: audioSeconds, workSeconds: workSeconds)
        guard speedMonitor.verdict == .tooSlow, !settings.naturalVoiceTooSlow else { return }
        let factor = speedMonitor.realTimeFactor ?? 0
        Self.log.notice("natural voice too slow (\(factor, format: .fixed(precision: 2), privacy: .public)x real time)")
        settings.naturalVoiceTooSlow = true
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

    /// Texture size: sharper on iPads with memory to spare, lighter everywhere else.
    static var textureWidth: Int {
        GlobeQuality.textureWidth(isPad: UIDevice.current.userInterfaceIdiom == .pad,
                                  physicalMemory: ProcessInfo.processInfo.physicalMemory)
    }

    func load() async {
        guard case .loading = state else { return }
        do {
            let language = AppLanguage.current
            let (atlas, overviews, names) = try await Task.detached(priority: .userInitiated) {
                let names = PlaceNameBook.load(for: language, from: .main)
                return (try WorldAtlas.load(from: .main).localized(names),
                        try CountryOverviewBook.load(from: .main).localized(names), names)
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
            let facts = BundleFactRepository(language: language, names: names)
            let session = GameSession(resolver: LandingResolver(atlas: atlas), facts: facts, speaker: speaker,
                                      settings: settings, profiles: profiles, store: store, overviews: overviews,
                                      generator: factGenerator)
            AppModel.wire(session: session, globe: globe)
            state = .ready(session: session, globe: globe)
            // Only load the natural voice's models when it is the one reading.
            if voicePlan.engine == .natural { await voice?.prepare() }
        } catch {
            state = .failed(String(localized: "Globe Time could not load its map. \(error.localizedDescription)"))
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
