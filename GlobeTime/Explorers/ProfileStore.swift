import Foundation
import Observation

/// Saves explorer profiles and each explorer's progress, and tracks who is playing right now.
@MainActor
@Observable
final class ProfileStore {
    enum Keys {
        static let profiles = "explorers.profiles.v1"
        static let progressPrefix = "explorers.progress.v1."
        static let lastActive = "explorers.lastActive"
    }

    private(set) var profiles: [ExplorerProfile] = []
    private(set) var activeProfileId: UUID?
    private var progressById: [UUID: ExplorerProgress] = [:]

    @ObservationIgnored private let store: KeyValueStoring
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()

    init(store: KeyValueStoring) {
        self.store = store
        profiles = Self.decode([ExplorerProfile].self, from: store.string(forKey: Keys.profiles), using: decoder) ?? []
        for profile in profiles {
            let saved = store.string(forKey: Keys.progressPrefix + profile.id.uuidString)
            progressById[profile.id] = Self.decode(ExplorerProgress.self, from: saved, using: decoder) ?? ExplorerProgress()
        }
        // Nobody is signed in at launch: every cold start opens on the "Who's exploring?" picker,
        // even with a single explorer, so a child always chooses who is playing.
    }

    // MARK: - Profiles

    var activeProfile: ExplorerProfile? {
        activeProfileId.flatMap { id in profiles.first { $0.id == id } }
    }

    /// The id the picker should suggest first (the last explorer who played).
    var lastActiveProfileId: UUID? {
        store.string(forKey: Keys.lastActive).flatMap(UUID.init(uuidString:))
    }

    /// Creates and selects a new explorer. Returns nil when the name is blank.
    @discardableResult
    func createProfile(name: String, avatar: AvatarKind, readingLevel: ReadingLevel = ExplorerProfile.defaultReadingLevel,
                       now: Date = Date()) -> ExplorerProfile? {
        guard let cleaned = ExplorerProfile.cleanedName(name) else { return nil }
        let profile = ExplorerProfile(id: UUID(), name: cleaned, avatar: avatar, createdAt: now, readingLevel: readingLevel)
        profiles.append(profile)
        progressById[profile.id] = ExplorerProgress()
        saveProfiles()
        saveProgress(for: profile.id)
        select(profile.id)
        return profile
    }

    @discardableResult
    func updateProfile(id: UUID, name: String, avatar: AvatarKind, readingLevel: ReadingLevel? = nil) -> Bool {
        guard let cleaned = ExplorerProfile.cleanedName(name), let index = profiles.firstIndex(where: { $0.id == id }) else {
            return false
        }
        profiles[index].name = cleaned
        profiles[index].avatar = avatar
        if let readingLevel { profiles[index].readingLevel = readingLevel }
        saveProfiles()
        return true
    }

    /// The active explorer's reading level (Storyteller when nobody is signed in).
    var activeReadingLevel: ReadingLevel {
        activeProfile?.readingLevel ?? ExplorerProfile.defaultReadingLevel
    }

    /// Changes how hard the active explorer's facts read, from the fact card's easier/harder buttons.
    func setActiveReadingLevel(_ level: ReadingLevel) {
        guard let id = activeProfileId else { return }
        setReadingLevel(level, for: id)
    }

    /// Changes any explorer's reading level, from Settings.
    func setReadingLevel(_ level: ReadingLevel, for id: UUID) {
        guard let index = profiles.firstIndex(where: { $0.id == id }),
              profiles[index].readingLevel != level else { return }
        profiles[index].readingLevel = level
        saveProfiles()
    }

    func deleteProfile(id: UUID) {
        profiles.removeAll { $0.id == id }
        progressById[id] = nil
        store.set(nil as String?, forKey: Keys.progressPrefix + id.uuidString)
        if activeProfileId == id { activeProfileId = nil }
        if lastActiveProfileId == id { store.set(nil as String?, forKey: Keys.lastActive) }
        saveProfiles()
    }

    func select(_ id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        activeProfileId = id
        store.set(id.uuidString, forKey: Keys.lastActive)
    }

    /// Back to the "Who's exploring?" picker.
    func signOut() {
        activeProfileId = nil
    }

    // MARK: - Progress

    func progress(for id: UUID) -> ExplorerProgress {
        progressById[id] ?? ExplorerProgress()
    }

    var activeProgress: ExplorerProgress {
        activeProfileId.map(progress(for:)) ?? ExplorerProgress()
    }

    /// Applies a change to the active explorer's progress and saves it.
    func updateActiveProgress(_ change: (inout ExplorerProgress) -> Void) {
        guard let id = activeProfileId else { return }
        var progress = progress(for: id)
        change(&progress)
        progressById[id] = progress
        saveProgress(for: id)
    }

    func resetProgress(for id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        progressById[id] = ExplorerProgress()
        saveProgress(for: id)
    }

    // MARK: - Persistence

    private func saveProfiles() {
        store.set(Self.encode(profiles, using: encoder), forKey: Keys.profiles)
    }

    private func saveProgress(for id: UUID) {
        store.set(Self.encode(progress(for: id), using: encoder), forKey: Keys.progressPrefix + id.uuidString)
    }

    private static func encode<T: Encodable>(_ value: T, using encoder: JSONEncoder) -> String? {
        guard let data = try? encoder.encode(value) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from string: String?, using decoder: JSONDecoder) -> T? {
        guard let data = string?.data(using: .utf8) else { return nil }
        return try? decoder.decode(type, from: data)
    }
}
