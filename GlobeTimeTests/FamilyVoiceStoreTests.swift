import XCTest
@testable import GlobeTime

@MainActor
final class FamilyVoiceStoreTests: XCTestCase {
    private var directory: URL!
    private var store: InMemoryStore!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = InMemoryStore()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testAddingMovesTheFileAndPersists() throws {
        let voices = FamilyVoiceStore(store: store, directory: directory)
        let conds = try makeCondsFile(contents: "grandpa")
        let added = try XCTUnwrap(try voices.add(name: "  Grandpa  ", condsFile: conds, recordingSeconds: 31))
        XCTAssertEqual(added.name, "Grandpa")
        XCTAssertFalse(FileManager.default.fileExists(atPath: conds.path), "the temporary file is moved, not copied")
        XCTAssertEqual(try String(contentsOf: voices.condsURL(for: added.id), encoding: .utf8), "grandpa")

        let reloaded = FamilyVoiceStore(store: store, directory: directory)
        XCTAssertEqual(reloaded.voices, [added])
        XCTAssertEqual(reloaded.voice(id: added.id)?.recordingSeconds, 31)
    }

    func testBlankNamesAreRejected() throws {
        let voices = FamilyVoiceStore(store: store, directory: directory)
        XCTAssertNil(try voices.add(name: "   ", condsFile: try makeCondsFile(), recordingSeconds: 30))
        XCTAssertTrue(voices.voices.isEmpty)
    }

    func testLongNamesAreShortened() throws {
        let voices = FamilyVoiceStore(store: store, directory: directory)
        let added = try voices.add(name: String(repeating: "a", count: 60), condsFile: try makeCondsFile(), recordingSeconds: 30)
        XCTAssertEqual(added?.name.count, FamilyVoice.maxNameLength)
    }

    func testRenameAndDelete() throws {
        let voices = FamilyVoiceStore(store: store, directory: directory)
        let added = try XCTUnwrap(try voices.add(name: "Mom", condsFile: try makeCondsFile(), recordingSeconds: 30))
        XCTAssertTrue(voices.rename(id: added.id, to: "Mama"))
        XCTAssertFalse(voices.rename(id: added.id, to: " "))
        XCTAssertEqual(FamilyVoiceStore(store: store, directory: directory).voices.first?.name, "Mama")

        voices.delete(id: added.id)
        XCTAssertTrue(voices.voices.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: voices.condsURL(for: added.id).path))
        XCTAssertTrue(FamilyVoiceStore(store: store, directory: directory).voices.isEmpty)
    }

    func testVoicesWhoseFileIsMissingAreDropped() throws {
        let voices = FamilyVoiceStore(store: store, directory: directory)
        let kept = try XCTUnwrap(try voices.add(name: "Dad", condsFile: try makeCondsFile(), recordingSeconds: 30))
        let lost = try XCTUnwrap(try voices.add(name: "Aunt Jo", condsFile: try makeCondsFile(), recordingSeconds: 30))
        try FileManager.default.removeItem(at: voices.condsURL(for: lost.id))
        XCTAssertEqual(FamilyVoiceStore(store: store, directory: directory).voices, [kept])
    }
}
