import Foundation
import Observation

/// The heart of Globe Time: spin, land, choose a level, hear a fact.
@MainActor
@Observable
final class GameSession {
    enum Phase: Equatable {
        case ready
        case spinning
        case landed(Landing)
        case fact(landing: Landing, entry: CatalogEntry, fact: Fact)

        var landing: Landing? {
            switch self {
            case .landed(let landing): return landing
            case .fact(let landing, _, _): return landing
            default: return nil
            }
        }

        var isSpinning: Bool { self == .spinning }
    }

    static let lastLandingWasWaterKey = "session.lastLandingWasWater"

    private(set) var phase: Phase = .ready
    /// Text currently being read aloud (greeting or fact) and the word being spoken.
    private(set) var spokenText: String?
    private(set) var spokenRange: NSRange?
    private(set) var isSpeaking = false
    /// Set when a fact file could not be loaded; shown instead of a fact.
    private(set) var contentProblem: String?
    private(set) var lastLandingWasWater: Bool

    let resolver: LandingResolver
    let settings: AppSettings
    private let facts: FactProviding
    private var picker: FactPicker
    private let speaker: SpeechSpeaking
    private let store: KeyValueStoring

    /// Called after a landing is resolved so the globe can drop the pin (possibly nudged).
    var onLanded: ((Landing) -> Void)?
    /// Called when the player chooses to spin again so the globe can clear the pin.
    var onReset: (() -> Void)?

    /// How many of a place's facts have been heard so far.
    func heardCount(for entry: CatalogEntry) -> Int {
        picker.heardCount(for: entry.id)
    }

    init(resolver: LandingResolver, facts: FactProviding, speaker: SpeechSpeaking, settings: AppSettings,
         store: KeyValueStoring, generator: any RandomNumberGenerator = SystemRandomNumberGenerator()) {
        self.resolver = resolver
        self.facts = facts
        self.speaker = speaker
        self.settings = settings
        self.store = store
        self.picker = FactPicker(store: store, generator: generator)
        self.lastLandingWasWater = store.bool(forKey: GameSession.lastLandingWasWaterKey) ?? false
        speaker.onProgress = { [weak self] progress in
            guard let self, progress.text == self.spokenText else { return }
            self.spokenRange = progress.range
        }
        speaker.onFinish = { [weak self] in
            self?.isSpeaking = false
            self?.spokenRange = nil
        }
    }

    // MARK: - Globe events

    func globeStartedSpinning() {
        stopSpeaking()
        phase = .spinning
    }

    /// The globe ran out of momentum without anyone touching it.
    func globeStoppedOnItsOwn() {
        if phase == .spinning {
            phase = .ready
        }
    }

    /// A finger stopped the globe (or tapped it) at `coordinate`.
    func land(at coordinate: GeoCoordinate) {
        let landing = resolver.resolve(coordinate, allowWater: !lastLandingWasWater)
        lastLandingWasWater = landing.isWater
        store.set(landing.isWater, forKey: GameSession.lastLandingWasWaterKey)
        phase = .landed(landing)
        onLanded?(landing)
        if settings.autoRead {
            speak(greeting(for: landing))
        }
    }

    // MARK: - Facts

    func choose(_ entry: CatalogEntry) {
        guard let landing = phase.landing else { return }
        tellFact(for: entry, landing: landing)
    }

    func anotherFact() {
        guard case .fact(let landing, let entry, _) = phase else { return }
        tellFact(for: entry, landing: landing)
    }

    func repeatFact() {
        guard case .fact(_, _, let fact) = phase else { return }
        speak(fact.text)
    }

    /// Back to the level picker without spinning again.
    func backToLevels() {
        guard let landing = phase.landing else { return }
        stopSpeaking()
        phase = .landed(landing)
    }

    func spinAgain() {
        stopSpeaking()
        phase = .ready
        onReset?()
    }

    func resetProgress() {
        picker.resetAll()
    }

    private func tellFact(for entry: CatalogEntry, landing: Landing) {
        do {
            let place = try facts.place(id: entry.id)
            guard let fact = picker.nextFact(for: place) else {
                contentProblem = "No facts found for \(entry.name) yet."
                return
            }
            contentProblem = nil
            phase = .fact(landing: landing, entry: entry, fact: fact)
            if settings.autoRead {
                speak(fact.text)
            } else {
                stopSpeaking()
            }
        } catch {
            contentProblem = "The facts for \(entry.name) are still being written."
            phase = .landed(landing)
        }
    }

    // MARK: - Speech

    func greeting(for landing: Landing) -> String {
        if landing.isWater {
            let name = landing.headlineEntry?.nameWithArticle ?? "the ocean"
            if let body = landing.waterBodyName {
                return "Splash! You landed in the \(body), part of \(name)."
            }
            return "Splash! You landed in \(name)."
        }
        let primary = landing.primaryEntry?.nameWithArticle ?? "the world"
        if landing.wasNudgedToLand {
            return "Splash! We were just in the water, so let's hop to the nearest land: \(primary)!"
        }
        if let state = landing.entry(for: .state) {
            return "You landed in \(state.name), in \(primary)!"
        }
        return "You landed in \(primary)!"
    }

    func speak(_ text: String) {
        spokenText = text
        spokenRange = nil
        isSpeaking = true
        speaker.speak(text, settings: settings.voiceSettings)
    }

    func stopSpeaking() {
        speaker.stop()
        isSpeaking = false
        spokenRange = nil
    }
}
