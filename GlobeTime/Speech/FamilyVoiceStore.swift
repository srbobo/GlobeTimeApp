import Foundation
import Observation

/// A voice a grown-up recorded on this device. Only the voice's conditioning file
/// (what Chatterbox needs to sound like them) is kept; the raw recording is deleted.
struct FamilyVoice: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    var name: String
    let createdAt: Date
    /// Length of the reading the voice was cloned from, in seconds.
    let recordingSeconds: Double

    static let maxNameLength = 24

    static func cleanedName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maxNameLength))
    }
}

/// Saves the family voices list and their conditioning files.
@MainActor
@Observable
final class FamilyVoiceStore {
    enum Keys {
        static let voices = "voices.family.v1"
    }

    private(set) var voices: [FamilyVoice] = []

    @ObservationIgnored private let store: KeyValueStoring
    @ObservationIgnored let directory: URL
    @ObservationIgnored private let fileManager = FileManager.default

    /// `directory` holds one `<id>-conds.safetensors` per voice.
    init(store: KeyValueStoring, directory: URL) {
        self.store = store
        self.directory = directory
        let saved = store.string(forKey: Keys.voices).flatMap { $0.data(using: .utf8) }
        let decoded = saved.flatMap { try? JSONDecoder().decode([FamilyVoice].self, from: $0) } ?? []
        // A voice whose file went missing cannot be spoken; drop it rather than fail later.
        voices = decoded.filter { fileManager.fileExists(atPath: condsURL(for: $0.id).path) }
        if voices.count != decoded.count { save() }
    }

    /// Application Support/FamilyVoices. Backed up with the device, since a recording
    /// of a grandparent may not be possible to make again.
    static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FamilyVoices", isDirectory: true)
    }

    func condsURL(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString)-conds.safetensors")
    }

    func voice(id: UUID) -> FamilyVoice? {
        voices.first { $0.id == id }
    }

    /// Moves a freshly cloned conditioning file into the store. Returns nil for a blank name.
    @discardableResult
    func add(name: String, condsFile: URL, recordingSeconds: Double, now: Date = Date()) throws -> FamilyVoice? {
        guard let cleaned = FamilyVoice.cleanedName(name) else { return nil }
        try prepareDirectory()
        let voice = FamilyVoice(id: UUID(), name: cleaned, createdAt: now, recordingSeconds: recordingSeconds)
        try fileManager.moveItem(at: condsFile, to: condsURL(for: voice.id))
        voices.append(voice)
        save()
        return voice
    }

    @discardableResult
    func rename(id: UUID, to name: String) -> Bool {
        guard let cleaned = FamilyVoice.cleanedName(name), let index = voices.firstIndex(where: { $0.id == id }) else {
            return false
        }
        voices[index].name = cleaned
        save()
        return true
    }

    func delete(id: UUID) {
        try? fileManager.removeItem(at: condsURL(for: id))
        voices.removeAll { $0.id == id }
        save()
    }

    private func prepareDirectory() throws {
        guard !fileManager.fileExists(atPath: directory.path) else { return }
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(voices) else { return }
        store.set(String(data: data, encoding: .utf8), forKey: Keys.voices)
    }
}
