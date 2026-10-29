import CryptoKit
import Foundation

/// Keeps generated sentences on disk so a fact heard again (three times to master it)
/// plays instantly and sounds the same each time. Files are 16-bit PCM named
/// `<voice key>-<hash>.pcm`, so deleting a family voice can delete its audio too.
/// The oldest files are removed once the folder passes `byteLimit`.
final class SpeechAudioCache: @unchecked Sendable {
    /// Bump when the model or tone settings change so old audio is not reused.
    static let version = "nano-3fb8f1a-v1"

    let directory: URL
    let byteLimit: Int
    private let lock = NSLock()

    init(directory: URL = SpeechAudioCache.defaultDirectory(), byteLimit: Int = 300_000_000) {
        self.directory = directory
        self.byteLimit = byteLimit
    }

    static func defaultDirectory() -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SpeechAudio", isDirectory: true)
    }

    /// `voiceKey` must be filename-safe (a tone name or a UUID string).
    func fileURL(text: String, voiceKey: String, tone: VoiceTone) -> URL {
        let digest = SHA256.hash(data: Data("\(Self.version)|\(voiceKey)|\(tone.rawValue)|\(text)".utf8))
        let hash = digest.prefix(16).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent("\(voiceKey)-\(hash).pcm")
    }

    func samples(text: String, voiceKey: String, tone: VoiceTone) -> [Float]? {
        let url = fileURL(text: text, voiceKey: voiceKey, tone: tone)
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        // Touch the file so pruning removes the least recently heard audio first.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return Self.decode(data)
    }

    func store(_ samples: [Float], text: String, voiceKey: String, tone: VoiceTone) {
        guard !samples.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? Self.encode(samples).write(to: fileURL(text: text, voiceKey: voiceKey, tone: tone), options: .atomic)
        prune()
    }

    /// Removes every sentence spoken in one voice.
    func removeAll(voiceKey: String) {
        lock.lock()
        defer { lock.unlock() }
        for url in files() where url.lastPathComponent.hasPrefix(voiceKey + "-") {
            try? FileManager.default.removeItem(at: url)
        }
    }

    static func encode(_ samples: [Float]) -> Data {
        var data = Data(capacity: samples.count * 2)
        for sample in samples {
            let value = Int16((max(-1, min(1, sample)) * Float(Int16.max)).rounded())
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        return data
    }

    static func decode(_ data: Data) -> [Float] {
        let count = data.count / 2
        return data.withUnsafeBytes { raw in
            (0..<count).map { index in
                Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: index * 2, as: Int16.self))) / Float(Int16.max)
            }
        }
    }

    private func files() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]))
            ?? []
    }

    private func prune() {
        let entries = files().compactMap { url -> (url: URL, size: Int, date: Date)? in
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.size }
        for entry in entries.sorted(by: { $0.date < $1.date }) where total > byteLimit {
            try? FileManager.default.removeItem(at: entry.url)
            total -= entry.size
        }
    }
}
