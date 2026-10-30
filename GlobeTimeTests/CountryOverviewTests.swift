import XCTest
@testable import GlobeTime

final class CountryOverviewTests: XCTestCase {
    private static let book: CountryOverviewBook = {
        do {
            return try CountryOverviewBook.load(from: .main)
        } catch {
            fatalError("Could not load country overviews from the app bundle: \(error)")
        }
    }()

    private func overview(flag: String? = "FR", capitals: [String] = ["Paris"]) -> CountryOverview {
        CountryOverview(id: "country-test", flag: flag, capitals: capitals,
                        hello: .init(word: "Bonjour", language: "French", sayIt: "bohn-ZHOOR", script: nil))
    }

    // MARK: - Model

    func testFlagEmojiIsBuiltFromRegionalIndicators() {
        XCTAssertEqual(overview(flag: "FR").flagEmoji, "🇫🇷")
        XCTAssertEqual(overview(flag: "us").flagEmoji, "🇺🇸")
        XCTAssertEqual(overview(flag: "XK").flagEmoji, "🇽🇰")
    }

    func testMissingOrMalformedFlagHasNoEmoji() {
        XCTAssertNil(overview(flag: nil).flagEmoji)
        XCTAssertNil(overview(flag: "FRA").flagEmoji)
        XCTAssertNil(overview(flag: "F1").flagEmoji)
    }

    func testCapitalTextJoinsOneTwoOrThreeCities() {
        XCTAssertEqual(overview(capitals: ["Paris"]).capitalText, "Paris")
        XCTAssertEqual(overview(capitals: ["Paris"]).capitalTitle, "Capital")
        XCTAssertEqual(overview(capitals: ["Sucre", "La Paz"]).capitalText, "Sucre and La Paz")
        XCTAssertEqual(overview(capitals: ["Sucre", "La Paz"]).capitalTitle, "Capitals")
        XCTAssertEqual(overview(capitals: ["Pretoria", "Cape Town", "Bloemfontein"]).capitalText,
                       "Pretoria, Cape Town, and Bloemfontein")
        XCTAssertNil(overview(capitals: []).capitalText)
    }

    func testDecodesOptionalFields() throws {
        let json = """
        {"countries": [
          {"id": "country-jpn", "flag": "JP", "capitals": ["Tokyo"],
           "hello": {"word": "Konnichiwa", "language": "Japanese", "sayIt": "kohn-NEE-chee-wah", "script": "こんにちは"}},
          {"id": "country-sol", "capitals": ["Hargeisa"]}
        ]}
        """
        let book = try CountryOverviewBook.load(from: Data(json.utf8))
        XCTAssertEqual(book.count, 2)
        XCTAssertEqual(book["country-jpn"]?.hello?.script, "こんにちは")
        XCTAssertNil(book["country-sol"]?.flag)
        XCTAssertNil(book["country-sol"]?.hello)
    }

    // MARK: - Landings

    func testLandOnFranceShowsItsOverview() throws {
        let landing = TestAtlas.resolver.resolve(Spots.paris, allowWater: true)
        let overview = try XCTUnwrap(Self.book.overview(for: landing))
        XCTAssertEqual(overview.flagEmoji, "🇫🇷")
        XCTAssertEqual(overview.capitalText, "Paris")
        XCTAssertEqual(overview.hello?.word, "Bonjour")
        XCTAssertEqual(overview.hello?.language, "French")
    }

    func testStateAndCityLandingsUseTheirCountry() throws {
        let landing = TestAtlas.resolver.resolve(Spots.kansas, allowWater: true)
        XCTAssertNotNil(landing.entry(for: .city))
        XCTAssertEqual(try XCTUnwrap(Self.book.overview(for: landing)).capitalText, "Washington, D.C.")
    }

    func testWaterAndAntarcticaHaveNoOverview() {
        XCTAssertNil(Self.book.overview(for: TestAtlas.resolver.resolve(Spots.midPacific, allowWater: true)))
        XCTAssertNil(Self.book.overview(for: TestAtlas.resolver.resolve(Spots.antarctica, allowWater: true)))
    }

    // MARK: - Shipped content

    func testEveryCountryOnTheGlobeHasAnOverview() {
        let countries = TestAtlas.shared.catalog.entries(of: .country).map(\.id)
            .filter { $0 != WorldAtlas.antarcticaCountryId }
        let missing = countries.filter { Self.book[$0] == nil }
        XCTAssertEqual(missing, [], "countries without an overview")
        let unknown = Self.book.overviews.keys.filter { TestAtlas.shared.catalog[$0]?.level != .country }
        XCTAssertEqual(unknown, [], "overviews for ids that are not countries in the catalog")
    }

    func testShippedOverviewsAreComplete() {
        for overview in Self.book.overviews.values {
            if overview.flag != nil {
                XCTAssertNotNil(overview.flagEmoji, "\(overview.id) has a bad flag code")
            }
            XCTAssertFalse(overview.capitals.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }, overview.id)
            guard let hello = overview.hello else {
                XCTFail("\(overview.id) has no hello")
                continue
            }
            XCTAssertFalse(hello.word.isEmpty, overview.id)
            XCTAssertFalse(hello.language.isEmpty, overview.id)
            if hello.word != "Hello" {
                XCTAssertNotNil(hello.sayIt, "\(overview.id) needs a sound-it-out spelling")
            }
        }
    }

    func testMostCountriesHaveAFlagAndCapital() {
        let values = Array(Self.book.overviews.values)
        XCTAssertGreaterThanOrEqual(values.filter { $0.flagEmoji != nil }.count, values.count - 2)
        XCTAssertGreaterThanOrEqual(values.filter { $0.capitalText != nil }.count, values.count - 4)
    }
}
