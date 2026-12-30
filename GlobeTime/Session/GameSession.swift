import Foundation
import Observation

/// The heart of Globe Time: spin, land, choose a level, hear one fact, spin again.
@MainActor
@Observable
final class GameSession {
    enum Phase: Equatable {
        case ready
        case spinning
        case landed(Landing)
        case fact(landing: Landing, entry: CatalogEntry, fact: Fact, index: Int)

        var landing: Landing? {
            switch self {
            case .landed(let landing): return landing
            case .fact(let landing, _, _, _): return landing
            default: return nil
            }
        }

        var isSpinning: Bool { self == .spinning }
    }

    static let lastLandingWasWaterKey = "session.lastLandingWasWater"

    private(set) var phase: Phase = .ready
    /// Text currently being read aloud and the word being spoken.
    private(set) var spokenText: String?
    private(set) var spokenRange: NSRange?
    private(set) var isSpeaking = false
    /// Set when a fact file could not be loaded; shown instead of a fact.
    private(set) var contentProblem: String?
    private(set) var lastLandingWasWater: Bool
    /// A cheer shown once per day when the explorer's first activity extends their streak.
    private(set) var streakCheer: String?

    let resolver: LandingResolver
    let overviews: CountryOverviewBook
    let settings: AppSettings
    let profiles: ProfileStore
    @ObservationIgnored private let facts: FactProviding
    @ObservationIgnored private let speaker: SpeechSpeaking
    @ObservationIgnored private let store: KeyValueStoring
    @ObservationIgnored private var generator: AnyRandomGenerator
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored let calendar: Calendar

    /// Called after a landing is resolved so the globe can drop the pin (possibly nudged).
    @ObservationIgnored var onLanded: ((Landing) -> Void)?
    /// Called when the player chooses to spin again so the globe can clear the pin.
    @ObservationIgnored var onReset: (() -> Void)?

    init(resolver: LandingResolver, facts: FactProviding, speaker: SpeechSpeaking, settings: AppSettings,
         profiles: ProfileStore, store: KeyValueStoring, overviews: CountryOverviewBook = CountryOverviewBook(),
         generator: any RandomNumberGenerator = SystemRandomNumberGenerator(),
         now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.resolver = resolver
        self.overviews = overviews
        self.facts = facts
        self.speaker = speaker
        self.settings = settings
        self.profiles = profiles
        self.store = store
        self.generator = AnyRandomGenerator(generator)
        self.now = now
        self.calendar = calendar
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

    var catalog: PlaceCatalog { resolver.atlas.catalog }
    var explorerName: String { profiles.activeProfile?.name ?? String(localized: "Explorer", comment: "Name used when no explorer is signed in") }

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
        contentProblem = nil
        phase = .landed(landing)
        onLanded?(landing)
        if settings.autoRead {
            speak(greeting(for: landing))
        }
    }

    /// Flag, capital and hello for the country under the pin (nil for water).
    func overview(for landing: Landing) -> CountryOverview? {
        overviews.overview(for: landing)
    }

    // MARK: - Facts (one per spin)

    func choose(_ entry: CatalogEntry) {
        guard case .landed(let landing) = phase else { return }
        do {
            let place = try facts.place(id: entry.id)
            let progress = profiles.activeProgress
            guard let index = FactPicker.chooseIndex(factCount: place.facts.count,
                                                     views: { progress.views(placeId: place.id, index: $0) },
                                                     lastIndex: progress.lastFactIndex[place.id],
                                                     using: &generator) else {
                contentProblem = String(localized: "No facts found for \(entry.name) yet.")
                return
            }
            let fact = place.facts[index]
            profiles.updateActiveProgress { $0.recordView(of: FactRef(placeId: place.id, index: index)) }
            recordActivity()
            contentProblem = nil
            phase = .fact(landing: landing, entry: entry, fact: fact, index: index)
            if settings.autoRead {
                speak(fact.text(at: readingLevel))
            } else {
                stopSpeaking()
            }
        } catch {
            contentProblem = String(localized: "The facts for \(entry.name) are still being written.")
        }
    }

    func repeatFact() {
        guard let factText else { return }
        speak(factText)
    }

    // MARK: - Reading level

    /// How hard the active explorer's facts read.
    var readingLevel: ReadingLevel { profiles.activeReadingLevel }

    /// The current fact's text at the explorer's reading level.
    var factText: String? {
        guard case .fact(_, _, let fact, _) = phase else { return nil }
        return fact.text(at: readingLevel)
    }

    func readEasier() {
        if let easier = readingLevel.easier { changeReadingLevel(to: easier) }
    }

    func readHarder() {
        if let harder = readingLevel.harder { changeReadingLevel(to: harder) }
    }

    /// Saves the new level for this explorer (so the next fact matches) and rereads the fact at it.
    func changeReadingLevel(to level: ReadingLevel) {
        guard level != readingLevel else { return }
        profiles.setActiveReadingLevel(level)
        guard let factText else { return }
        if settings.autoRead {
            speak(factText)
        } else {
            stopSpeaking()
        }
    }

    func spinAgain() {
        stopSpeaking()
        contentProblem = nil
        phase = .ready
        onReset?()
    }

    /// How many times the active explorer has seen a fact (drives the star row).
    func views(of entry: CatalogEntry, index: Int) -> Int {
        profiles.activeProgress.views(placeId: entry.id, index: index)
    }

    // MARK: - Explorers, streaks, quiz

    /// Leaves the current explorer's game and returns to the picker.
    func switchExplorer() {
        spinAgain()
        streakCheer = nil
        profiles.signOut()
    }

    func resetProgress() {
        guard let id = profiles.activeProfileId else { return }
        profiles.resetProgress(for: id)
    }

    var streak: StreakSummary {
        StreakCalculator.summary(activeDays: profiles.activeProgress.activeDays, today: now(), calendar: calendar)
    }

    func recentDays(count: Int) -> [DayActivity] {
        StreakCalculator.recentDays(count: count, activeDays: profiles.activeProgress.activeDays, today: now(), calendar: calendar)
    }

    func clearStreakCheer() {
        streakCheer = nil
    }

    /// Logs today as an active day; the first activity of a day earns a cheer.
    private func recordActivity() {
        let key = DayKey.key(for: now(), calendar: calendar)
        var isNewDay = false
        profiles.updateActiveProgress { isNewDay = $0.recordActivity(dayKey: key) }
        if isNewDay {
            streakCheer = StreakCalculator.cheer(for: streak, name: explorerName)
        }
    }

    /// A fresh quiz round from the explorer's mastered facts (locked when there are none).
    func makeQuiz() -> QuizSession {
        stopSpeaking()
        let questions = QuizBuilder.buildRound(from: profiles.activeProgress.masteredFacts, catalog: catalog,
                                               facts: facts, readingLevel: readingLevel, using: &generator)
        return QuizSession(
            questions: questions,
            speak: { [weak self] text in self?.speak(text) },
            stopSpeaking: { [weak self] in self?.stopSpeaking() },
            onAnswer: { [weak self] correct in
                self?.profiles.updateActiveProgress { $0.recordQuizAnswer(correct: correct) }
                self?.recordActivity()
            },
            onFinish: { [weak self] _, _ in
                self?.profiles.updateActiveProgress { $0.quizzesPlayed += 1 }
            })
    }

    // MARK: - Speech

    func greeting(for landing: Landing) -> String {
        if landing.isWater {
            let name = landing.headlineEntry?.nameWithArticle ?? String(localized: "the ocean")
            if let body = landing.waterBodyName {
                return String(localized: "Splash! You landed in \(CatalogEntry.withArticle(body)), part of \(name).",
                              comment: "Spoken when the pin lands in a sea or bay; the first place is the sea, the second its ocean")
            }
            return String(localized: "Splash! You landed in \(name).", comment: "Spoken when the pin lands in an ocean")
        }
        let primary = landing.primaryEntry?.nameWithArticle ?? String(localized: "the world")
        if landing.wasNudgedToLand {
            return String(localized: "Splash! We were just in the water, so let's hop to the nearest land: \(primary)!",
                          comment: "Spoken when a second water landing is moved to the nearest coast")
        }
        if let state = landing.entry(for: .state) {
            return String(localized: "You landed in \(state.name), in \(primary)!",
                          comment: "Spoken landing in a US state; the first place is the state, the second the country")
        }
        return String(localized: "You landed in \(primary)!", comment: "Spoken landing on land")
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
