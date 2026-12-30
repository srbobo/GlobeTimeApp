import XCTest
@testable import GlobeTime

/// Translated facts, place names, quiz masking and voices for the five non-English languages.
final class LocalizationContentTests: XCTestCase {
    private let spanishNames = PlaceNameBook(
        language: "es",
        places: ["country-fra": "Francia", "country-usa": "Estados Unidos", "city-paris": "París"],
        capitals: ["country-fra": ["París"], "country-bol": ["Sucre"]],
        languages: ["French": "francés"])

    private func englishPlace() -> Place {
        Place(id: "country-fra", name: "France", level: .country, parentId: "continent-europe", facts: [
            Fact(topic: .food, text: "French bakers make baguettes.",
                 levels: LeveledText(starter: "Bread!", early: "They bake bread.", growing: "Bakers make long bread.")),
            Fact(topic: .landmarks, text: "The Eiffel Tower is tall.")
        ])
    }

    private func translation(id: String = "country-fra", count: Int = 2) -> PlaceTranslation {
        let facts = (0..<count).map { index in
            PlaceTranslation.TranslatedFact(
                text: "Texto \(index).",
                levels: LeveledText(starter: "Uno \(index).", early: "Dos \(index).", growing: "Tres \(index)."))
        }
        return PlaceTranslation(id: id, language: "es", facts: facts)
    }

    // MARK: - Language

    func testLanguageComesFromTheLocalizationPrefix() {
        XCTAssertEqual(AppLanguage(localization: "zh-Hans"), .chinese)
        XCTAssertEqual(AppLanguage(localization: "es-419"), .spanish)
        XCTAssertEqual(AppLanguage(localization: "fr_CA"), .french)
        XCTAssertEqual(AppLanguage(localization: "ar"), .arabic)
        XCTAssertEqual(AppLanguage(localization: "hi"), .hindi)
        XCTAssertEqual(AppLanguage(localization: "en-GB"), .english)
        XCTAssertEqual(AppLanguage(localization: "de"), .english, "unsupported languages fall back to English")
        XCTAssertEqual(AppLanguage(localization: nil), .english)
    }

    func testOnlyEnglishUsesTheNaturalVoiceAndHasNoContentPrefix() {
        XCTAssertTrue(AppLanguage.english.usesNaturalVoice)
        XCTAssertNil(AppLanguage.english.contentPrefix)
        for language in AppLanguage.allCases where language != .english {
            XCTAssertFalse(language.usesNaturalVoice, language.rawValue)
            XCTAssertEqual(language.contentPrefix, language.rawValue)
        }
        XCTAssertTrue(AppLanguage.arabic.isRightToLeft)
        XCTAssertFalse(AppLanguage.chinese.separatesWordsWithSpaces)
    }

    @MainActor
    func testNonEnglishLanguagesAlwaysPlanAppleVoice() {
        let plan = AppModel.plan(settings: AppSettings(store: InMemoryStore()), hardware: nil, voice: nil,
                                 conditions: .normal, language: .hindi)
        XCTAssertEqual(plan.engine, .system)
    }

    // MARK: - Facts

    func testTranslationReplacesTextAndLevelsButKeepsTopics() {
        let place = englishPlace().translated(translation(), names: spanishNames)
        XCTAssertEqual(place.name, "Francia")
        XCTAssertEqual(place.facts.map(\.topic), [.food, .landmarks])
        XCTAssertEqual(place.facts[0].text(at: .storyteller), "Texto 0.")
        XCTAssertEqual(place.facts[0].text(at: .starter), "Uno 0.")
        XCTAssertEqual(place.facts[1].text(at: .growing), "Tres 1.")
    }

    func testMismatchedTranslationIsIgnored() {
        let shortFile = englishPlace().translated(translation(count: 1), names: spanishNames)
        XCTAssertEqual(shortFile.facts[0].text, "French bakers make baguettes.")
        XCTAssertEqual(shortFile.name, "Francia", "the name still comes from the name book")
        let wrongPlace = englishPlace().translated(translation(id: "country-deu"), names: nil)
        XCTAssertEqual(wrongPlace.facts[1].text, "The Eiffel Tower is tall.")
        XCTAssertEqual(wrongPlace.name, "France")
    }

    func testEnglishRepositoryReadsNoTranslation() {
        XCTAssertNil(BundleFactRepository(language: .english).translation(id: "country-fra"))
    }

    // MARK: - Names

    func testCatalogEntriesTakeTranslatedNamesWithoutTheEnglishArticle() {
        let usa = CatalogEntry(id: "country-usa", name: "United States", level: .country,
                               parentId: "continent-north-america", usesArticle: true)
        let localized = usa.localized(spanishNames)
        XCTAssertEqual(localized.name, "Estados Unidos")
        XCTAssertEqual(localized.nameWithArticle, "Estados Unidos")
        XCTAssertEqual(usa.localized(nil), usa)
        let unknown = CatalogEntry(id: "city-nowhere", name: "Nowhere", level: .city, parentId: nil, usesArticle: false)
        XCTAssertEqual(unknown.localized(spanishNames).name, "Nowhere")
    }

    func testOverviewTakesTranslatedCapitalsAndLanguageAndDropsTheEnglishSpelling() {
        let france = CountryOverview(id: "country-fra", flag: "FR", capitals: ["Paris"],
                                     hello: .init(word: "Bonjour", language: "French", sayIt: "bohn-ZHOOR", script: nil))
        let localized = france.localized(spanishNames)
        XCTAssertEqual(localized.capitals, ["París"])
        XCTAssertEqual(localized.hello?.language, "francés")
        XCTAssertEqual(localized.hello?.word, "Bonjour")
        XCTAssertNil(localized.hello?.sayIt)
        XCTAssertEqual(france.localized(nil), france)
    }

    func testCapitalListWithTheWrongCountStaysEnglish() {
        let bolivia = CountryOverview(id: "country-bol", flag: "BO", capitals: ["Sucre", "La Paz"], hello: nil)
        XCTAssertEqual(bolivia.localized(spanishNames).capitals, ["Sucre", "La Paz"])
    }

    func testCapitalsAreJoinedTheWayEachLanguageJoinsLists() {
        let southAfrica = CountryOverview(id: "country-zaf", flag: "ZA",
                                          capitals: ["Pretoria", "Cape Town", "Bloemfontein"], hello: nil)
        XCTAssertEqual(southAfrica.capitalText(locale: Locale(identifier: "en")), "Pretoria, Cape Town, and Bloemfontein")
        XCTAssertEqual(southAfrica.capitalText(locale: Locale(identifier: "es")), "Pretoria, Cape Town y Bloemfontein")
        XCTAssertNil(CountryOverview(id: "x", flag: nil, capitals: [], hello: nil).capitalText(locale: Locale(identifier: "fr")))
    }

    // MARK: - Quiz

    func testChineseNamesAreMaskedWithoutWordBoundaries() {
        let masked = FactMasker.mask("巴黎有一座很高的铁塔。", placeName: "巴黎", language: .chinese)
        XCTAssertEqual(masked.display, "???有一座很高的铁塔。")
        XCTAssertEqual(masked.maskedCount, 1)
        XCTAssertTrue(FactMasker.mentions("法国", in: "很多人住在法国。", language: .chinese))
    }

    func testSpacedLanguagesStillNeedWholeWords() {
        XCTAssertFalse(FactMasker.mentions("Irán", in: "Los iraníes comen arroz.", language: .spanish))
        let masked = FactMasker.mask("Francia tiene la Torre Eiffel.", placeName: "Francia", language: .spanish)
        XCTAssertEqual(masked.display, "??? tiene la Torre Eiffel.")
        XCTAssertFalse(masked.spoken.contains("Francia"))
        XCTAssertTrue(masked.spoken.first?.isUppercase ?? false)
    }

    // MARK: - Voices

    func testVoicesAreChosenForTheAppLanguageAndPreferredRegion() {
        let voices = [
            SystemVoiceDescriptor(identifier: "monica", name: "Mónica", language: "es-ES", qualityRank: 1, isNovelty: false),
            SystemVoiceDescriptor(identifier: "paulina", name: "Paulina", language: "es-MX", qualityRank: 1, isNovelty: false),
            SystemVoiceDescriptor(identifier: "samantha", name: "Samantha", language: "en-US", qualityRank: 2, isNovelty: false),
            SystemVoiceDescriptor(identifier: "tingting", name: "Tingting", language: "zh-CN", qualityRank: 0, isNovelty: false)
        ]
        XCTAssertEqual(SystemVoiceSelector.ranked(voices, language: .spanish).map(\.identifier), ["paulina", "monica"])
        XCTAssertEqual(SystemVoiceSelector.best(from: voices, language: .chinese)?.identifier, "tingting")
        XCTAssertNil(SystemVoiceSelector.best(from: voices, language: .arabic))
        XCTAssertEqual(SystemVoiceSelector.best(from: voices)?.identifier, "samantha")
    }

    // MARK: - Bundled content

    func testEveryBundledNameBookCoversTheCatalog() throws {
        let catalog = try WorldAtlas.load(from: .main).catalog
        for language in AppLanguage.allCases where language != .english {
            guard let names = PlaceNameBook.load(for: language, from: .main) else {
                XCTFail("names-\(language.rawValue).json is missing from the bundle")
                continue
            }
            XCTAssertEqual(names.language, language.rawValue)
            let missing = catalog.entries.keys.filter { (names.places[$0] ?? "").isEmpty }
            XCTAssertTrue(missing.isEmpty, "\(language.rawValue) has no name for \(missing.sorted().prefix(5))")
        }
    }

    func testEveryBundledTranslationMatchesItsEnglishPlace() throws {
        let english = BundleFactRepository(language: .english)
        for language in AppLanguage.allCases where language != .english {
            let repository = BundleFactRepository(language: language)
            for id in english.availablePlaceIds() {
                guard let translation = repository.translation(id: id) else { continue }
                let place = try english.place(id: id)
                XCTAssertEqual(translation.id, id)
                XCTAssertEqual(translation.language, language.rawValue, id)
                XCTAssertEqual(translation.facts.count, place.facts.count, "\(language.rawValue)-\(id)")
                for fact in translation.facts {
                    for text in [fact.text, fact.levels.starter, fact.levels.early, fact.levels.growing] {
                        XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, "\(language.rawValue)-\(id)")
                    }
                }
            }
        }
    }
}
