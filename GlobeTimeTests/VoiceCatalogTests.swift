import XCTest
@testable import GlobeTime

@MainActor
final class VoiceCatalogTests: XCTestCase {
    private let grandpa = FamilyVoice(id: UUID(), name: "Grandpa", createdAt: Date(), recordingSeconds: 30)

    func testNarratorComesInEveryTone() {
        XCTAssertEqual(VoiceCatalog.narrators.map(\.tone), VoiceTone.allCases)
        XCTAssertTrue(VoiceCatalog.narrators.allSatisfy { $0.source == .narrator })
        XCTAssertEqual(VoiceCatalog.narrators.first?.id, VoiceCatalog.defaultVoiceId)
        XCTAssertEqual(Set(VoiceCatalog.narrators.map(\.id)).count, VoiceTone.allCases.count)
    }

    func testFamilyVoicesFollowTheNarrator() {
        let choices = VoiceCatalog.choices(family: [grandpa])
        XCTAssertEqual(choices.count, VoiceTone.allCases.count + 1)
        XCTAssertEqual(choices.last?.name, "Grandpa")
        XCTAssertEqual(choices.last?.source, .family(grandpa.id))
        XCTAssertEqual(choices.last?.tone, .storyteller)
    }

    func testUnknownIdsFallBackToTheDefaultNarrator() {
        XCTAssertEqual(VoiceCatalog.choice(id: nil, family: []).id, VoiceCatalog.defaultVoiceId)
        XCTAssertEqual(VoiceCatalog.choice(id: "com.apple.voice.premium.en-US.Zoe", family: []).id, VoiceCatalog.defaultVoiceId)
        let deleted = VoiceCatalog.familyChoice(for: grandpa).id
        XCTAssertEqual(VoiceCatalog.choice(id: deleted, family: []).id, VoiceCatalog.defaultVoiceId)
        XCTAssertEqual(VoiceCatalog.choice(id: deleted, family: [grandpa]).name, "Grandpa")
        XCTAssertEqual(VoiceCatalog.choice(id: "narrator.bedtime", family: []).tone, .bedtime)
    }

    func testBedtimeIsCalmerThanAdventure() {
        XCTAssertLessThan(VoiceTone.bedtime.temperature, VoiceTone.adventure.temperature)
        XCTAssertGreaterThan(VoiceTone.bedtime.sentencePause, VoiceTone.adventure.sentencePause)
        XCTAssertLessThan(VoiceTone.bedtime.pace, VoiceTone.storyteller.pace)
        XCTAssertGreaterThan(VoiceTone.adventure.pace, VoiceTone.storyteller.pace)
        for tone in VoiceTone.allCases {
            let rate = VoiceSettings.default.speed * tone.pace
            XCTAssertTrue((0.8...1.2).contains(rate), "\(tone) keeps speech natural")
        }
    }

    func testResolvesNarratorAndFamilyVoices() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FamilyVoiceStore(store: InMemoryStore(), directory: directory)
        let conds = try makeCondsFile()
        let voice = try XCTUnwrap(try store.add(name: "Nana", condsFile: conds, recordingSeconds: 28))

        let narrator = AppModel.resolve(voiceId: "narrator.adventure", familyVoices: store)
        XCTAssertNil(narrator.conds)
        XCTAssertEqual(narrator.tone, .adventure)
        XCTAssertEqual(narrator.cacheKey, "narrator")

        let family = AppModel.resolve(voiceId: VoiceCatalog.familyChoice(for: voice).id, familyVoices: store)
        XCTAssertEqual(family.conds, store.condsURL(for: voice.id))
        XCTAssertEqual(family.cacheKey, voice.id.uuidString)

        store.delete(id: voice.id)
        XCTAssertNil(AppModel.resolve(voiceId: VoiceCatalog.familyChoice(for: voice).id, familyVoices: store).conds)
    }
}

/// A stand-in conditioning file in the temporary folder.
func makeCondsFile(contents: String = "conds") throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-conds.safetensors")
    try Data(contents.utf8).write(to: url)
    return url
}
