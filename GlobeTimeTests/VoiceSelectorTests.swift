import XCTest
@testable import GlobeTime

final class VoiceSelectorTests: XCTestCase {
    private let voices = [
        VoiceDescriptor(identifier: "fred", name: "Fred", language: "en-US", qualityRank: 0, isNovelty: false),
        VoiceDescriptor(identifier: "samantha", name: "Samantha", language: "en-US", qualityRank: 0, isNovelty: false),
        VoiceDescriptor(identifier: "zoe", name: "Zoe", language: "en-US", qualityRank: 2, isNovelty: false),
        VoiceDescriptor(identifier: "daniel", name: "Daniel", language: "en-GB", qualityRank: 2, isNovelty: false),
        VoiceDescriptor(identifier: "bubbles", name: "Bubbles", language: "en-US", qualityRank: 2, isNovelty: true),
        VoiceDescriptor(identifier: "amelie", name: "Amélie", language: "fr-CA", qualityRank: 2, isNovelty: false),
    ]

    func testBestVoicePrefersPremiumNaturalEnglishUS() {
        XCTAssertEqual(VoiceSelector.bestVoice(from: voices, preferredIdentifier: nil)?.identifier, "zoe")
    }

    func testRankingOrder() {
        let ranked = VoiceSelector.rankedVoices(from: voices).map(\.identifier)
        XCTAssertEqual(ranked, ["zoe", "daniel", "samantha", "bubbles", "fred"])
    }

    func testNonEnglishVoicesAreExcludedFromRanking() {
        XCTAssertFalse(VoiceSelector.rankedVoices(from: voices).contains { $0.identifier == "amelie" })
    }

    func testPreferredIdentifierWinsWhenInstalled() {
        XCTAssertEqual(VoiceSelector.bestVoice(from: voices, preferredIdentifier: "fred")?.identifier, "fred")
        XCTAssertEqual(VoiceSelector.bestVoice(from: voices, preferredIdentifier: "gone")?.identifier, "zoe")
    }

    func testFallsBackToAnyVoiceWhenNoEnglishVoice() {
        let french = [VoiceDescriptor(identifier: "a", name: "A", language: "fr-FR", qualityRank: 0, isNovelty: false)]
        XCTAssertEqual(VoiceSelector.bestVoice(from: french, preferredIdentifier: nil)?.identifier, "a")
        XCTAssertNil(VoiceSelector.bestVoice(from: [], preferredIdentifier: nil))
    }

    func testQualityTitles() {
        XCTAssertEqual(voices[0].qualityTitle, "Standard")
        XCTAssertEqual(voices[2].qualityTitle, "Premium")
        XCTAssertEqual(VoiceDescriptor(identifier: "x", name: "X", language: "en", qualityRank: 1, isNovelty: false).qualityTitle, "Enhanced")
    }

    func testVoiceSettingsDefaultsAreWithinSliderRange() {
        XCTAssertGreaterThanOrEqual(VoiceSettings.default.rate, VoiceSettings.minimumRate)
        XCTAssertLessThanOrEqual(VoiceSettings.default.rate, VoiceSettings.maximumRate)
    }
}
