import XCTest
@testable import GlobeTime

@MainActor
final class ProfileStoreTests: XCTestCase {
    func testStartsEmptyWithNobodySignedIn() {
        let profiles = ProfileStore(store: InMemoryStore())
        XCTAssertTrue(profiles.profiles.isEmpty)
        XCTAssertNil(profiles.activeProfile)
        XCTAssertEqual(profiles.activeProgress, ExplorerProgress())
    }

    func testCreatingAnExplorerSelectsThem() throws {
        let profiles = ProfileStore(store: InMemoryStore())
        let ava = try XCTUnwrap(profiles.createProfile(name: "  Ava ", avatar: .girl))
        XCTAssertEqual(ava.name, "Ava")
        XCTAssertEqual(profiles.activeProfile, ava)
        XCTAssertEqual(profiles.lastActiveProfileId, ava.id)
    }

    func testBlankNamesAreRejected() {
        let profiles = ProfileStore(store: InMemoryStore())
        XCTAssertNil(profiles.createProfile(name: "   ", avatar: .boy))
        XCTAssertTrue(profiles.profiles.isEmpty)
    }

    func testProfilesAndProgressSurviveARestart() throws {
        let store = InMemoryStore()
        let profiles = ProfileStore(store: store)
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy))
        profiles.updateActiveProgress { $0.recordView(of: FactRef(placeId: "country-fra", index: 2)) }

        let reopened = ProfileStore(store: store)
        XCTAssertEqual(reopened.profiles, [leo])
        XCTAssertNil(reopened.activeProfileId, "every launch starts on the picker, even with one explorer")
        XCTAssertEqual(reopened.lastActiveProfileId, leo.id)
        reopened.select(leo.id)
        XCTAssertEqual(reopened.activeProgress.views(placeId: "country-fra", index: 2), 1)
    }

    func testSeveralExplorersStartOnThePicker() throws {
        let store = InMemoryStore()
        let profiles = ProfileStore(store: store)
        profiles.createProfile(name: "Ava", avatar: .girl)
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy))
        let reopened = ProfileStore(store: store)
        XCTAssertNil(reopened.activeProfile)
        XCTAssertEqual(reopened.lastActiveProfileId, leo.id, "the picker highlights whoever played last")
    }

    func testEachExplorerHasTheirOwnProgress() throws {
        let profiles = ProfileStore(store: InMemoryStore())
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        profiles.updateActiveProgress { $0.recordView(of: FactRef(placeId: "country-usa", index: 0)) }
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy))
        XCTAssertEqual(profiles.activeProfileId, leo.id)
        XCTAssertEqual(profiles.activeProgress.factsSeenCount, 0)
        XCTAssertEqual(profiles.progress(for: ava.id).factsSeenCount, 1)
    }

    func testEditingAnExplorer() throws {
        let profiles = ProfileStore(store: InMemoryStore())
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        XCTAssertTrue(profiles.updateProfile(id: ava.id, name: "Ava Rose", avatar: .boy))
        XCTAssertEqual(profiles.activeProfile?.name, "Ava Rose")
        XCTAssertEqual(profiles.activeProfile?.avatar, .boy)
        XCTAssertFalse(profiles.updateProfile(id: ava.id, name: " ", avatar: .girl))
        XCTAssertFalse(profiles.updateProfile(id: UUID(), name: "Nobody", avatar: .girl))
    }

    func testReadingLevelsAreSavedPerExplorer() throws {
        let store = InMemoryStore()
        let profiles = ProfileStore(store: store)
        XCTAssertEqual(profiles.activeReadingLevel, .storyteller, "nobody signed in")
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl, readingLevel: .starter))
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy))
        XCTAssertEqual(leo.readingLevel, .storyteller)
        profiles.setActiveReadingLevel(.early)
        XCTAssertTrue(profiles.updateProfile(id: ava.id, name: "Ava", avatar: .girl, readingLevel: .growing))
        XCTAssertTrue(profiles.updateProfile(id: ava.id, name: "Ava", avatar: .girl), "no level keeps the saved one")

        let reloaded = ProfileStore(store: store)
        XCTAssertEqual(reloaded.profiles.map(\.readingLevel), [.growing, .early])
        reloaded.setActiveReadingLevel(.starter)
        XCTAssertEqual(reloaded.profiles.map(\.readingLevel), [.growing, .early], "needs someone signed in")
    }

    func testSettingsChangeAnyExplorersReadingLevel() throws {
        let store = InMemoryStore()
        let profiles = ProfileStore(store: store)
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        let leo = try XCTUnwrap(profiles.createProfile(name: "Leo", avatar: .boy))
        XCTAssertEqual(profiles.activeProfileId, leo.id)

        profiles.setReadingLevel(.starter, for: ava.id)
        XCTAssertEqual(profiles.profiles.map(\.readingLevel), [.starter, .storyteller], "only Ava changes")
        XCTAssertEqual(profiles.activeReadingLevel, .storyteller, "Leo is still playing at his own level")
        profiles.setReadingLevel(.growing, for: leo.id)
        XCTAssertEqual(profiles.activeReadingLevel, .growing)
        profiles.setReadingLevel(.early, for: UUID())
        XCTAssertEqual(ProfileStore(store: store).profiles.map(\.readingLevel), [.starter, .growing])
    }

    func testDeletingAnExplorerRemovesTheirProgress() throws {
        let store = InMemoryStore()
        let profiles = ProfileStore(store: store)
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        profiles.updateActiveProgress { $0.recordActivity(dayKey: "2026-10-06") }
        profiles.deleteProfile(id: ava.id)
        XCTAssertTrue(profiles.profiles.isEmpty)
        XCTAssertNil(profiles.activeProfile)
        XCTAssertNil(store.string(forKey: ProfileStore.Keys.progressPrefix + ava.id.uuidString))
        XCTAssertNil(profiles.lastActiveProfileId)
    }

    func testSignOutAndSelect() throws {
        let profiles = ProfileStore(store: InMemoryStore())
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        profiles.signOut()
        XCTAssertNil(profiles.activeProfile)
        profiles.updateActiveProgress { $0.quizzesPlayed = 99 }
        XCTAssertEqual(profiles.progress(for: ava.id).quizzesPlayed, 0, "nobody signed in means nothing is recorded")
        profiles.select(UUID())
        XCTAssertNil(profiles.activeProfile, "unknown ids are ignored")
        profiles.select(ava.id)
        XCTAssertEqual(profiles.activeProfile, ava)
    }

    func testResetProgress() throws {
        let profiles = ProfileStore(store: InMemoryStore())
        let ava = try XCTUnwrap(profiles.createProfile(name: "Ava", avatar: .girl))
        profiles.updateActiveProgress { $0.recordView(of: FactRef(placeId: "country-usa", index: 0)) }
        profiles.resetProgress(for: ava.id)
        XCTAssertEqual(profiles.activeProgress, ExplorerProgress())
    }

    func testCorruptSavedDataStartsFresh() {
        let store = InMemoryStore()
        store.set("not json", forKey: ProfileStore.Keys.profiles)
        XCTAssertTrue(ProfileStore(store: store).profiles.isEmpty)
    }
}
