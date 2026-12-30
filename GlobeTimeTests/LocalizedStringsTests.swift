import XCTest
@testable import GlobeTime

/// The app ships a String Catalog translated into five languages besides English.
final class LocalizedStringsTests: XCTestCase {
    private static let languages = ["zh-Hans", "hi", "es", "ar", "fr"]

    /// The `.lproj` folder for a language inside the app bundle, opened as a bundle of its own.
    private func bundle(for language: String) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), "\(language).lproj is missing")
        return try XCTUnwrap(Bundle(path: path))
    }

    private func text(_ key: String, in language: String) throws -> String {
        try bundle(for: language).localizedString(forKey: key, value: "⚠️missing", table: nil)
    }

    func testBundleShipsEnglishAndTheFiveTranslations() {
        for language in ["en"] + Self.languages {
            XCTAssertNotNil(Bundle.main.path(forResource: language, ofType: "lproj"), "\(language).lproj is missing")
            XCTAssertTrue(Bundle.main.localizations.contains(language), "\(language) is not a bundle localization")
        }
    }

    func testKnownKeysResolveToNonEnglishTextInEveryLanguage() throws {
        let keys = ["Spin again", "Who's exploring tonight?", "Grown-ups only", "Settings", "Close quiz", "Hear it again",
                    "Reading level", "Easier", "Harder", "Facts heard", "Language", "Starter", "Fun Fact"]
        for language in Self.languages {
            for key in keys {
                let value = try text(key, in: language)
                XCTAssertNotEqual(value, "⚠️missing", "\(language) has no translation of \(key)")
                XCTAssertNotEqual(value, key, "\(language) left \(key) in English")
                XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    func testSpanishMatchesTheCatalog() throws {
        XCTAssertEqual(try text("Who's exploring tonight?", in: "es"), "¿Quién explora esta noche?")
        XCTAssertEqual(try text("Spin again", in: "es"), "Girar otra vez")
    }

    func testPlaceNamesAreInsertedBareIntoSentences() throws {
        let templates: [(key: String, arguments: [String])] = [
            ("You landed in %@!", ["Francia"]),
            ("You landed in %@, in %@!", ["Texas", "Estados Unidos"]),
            ("Yes! It's %@!", ["الولايات المتحدة"]),
            ("Flag of %@", ["Allemagne"]),
            ("Play as %@", ["Ava"]),
            ("Spin the globe, %@!", ["Leo"]),
            ("What is %@ times %@?", ["seven", "eight"]),
            ("Is it %@?", ["A"]),
            ("%@, or %@", ["A", "B"]),
            ("%lld out of %lld", ["3", "5"]),
        ]
        for language in Self.languages {
            for (key, arguments) in templates {
                let format = try text(key, in: language)
                let result = String(format: format, locale: Locale(identifier: language), arguments: arguments.map(argument))
                for marker in ["%@", "%lld", "%1$", "%2$", "%3$"] {
                    XCTAssertFalse(result.contains(marker), "\(language): \(key) left \(marker) in \(result)")
                }
                for value in arguments where Int(value) == nil {
                    XCTAssertTrue(result.contains(value), "\(language): \(key) lost \(value) in \(result)")
                }
            }
        }
    }

    /// Numbers become `Int` arguments and everything else a string, so one list can drive %@ and %lld templates.
    private func argument(_ value: String) -> CVarArg {
        if let number = Int(value) { return number }
        return value as NSString
    }

    func testPluralsPickTheRightFormInEveryLanguage() throws {
        for language in Self.languages {
            let format = try text("%lld days in a row", in: language)
            for count in [1, 2, 5, 11, 100] {
                let result = String(format: format, locale: Locale(identifier: language), count)
                XCTAssertFalse(result.contains("%"), "\(language) \(count): \(result)")
                XCTAssertFalse(result.isEmpty)
            }
        }
        let english = try text("%lld days in a row", in: "en")
        XCTAssertEqual(String(format: english, locale: Locale(identifier: "en"), 1), "1 day in a row")
        XCTAssertEqual(String(format: english, locale: Locale(identifier: "en"), 4), "4 days in a row")
        let spanish = try text("%lld days in a row", in: "es")
        XCTAssertEqual(String(format: spanish, locale: Locale(identifier: "es"), 1), "1 día seguido")
        XCTAssertEqual(String(format: spanish, locale: Locale(identifier: "es"), 3), "3 días seguidos")
    }

    func testParentalGateNumbersAreSpelledInTheLanguage() {
        XCTAssertEqual(NumberWords.word(for: 7, locale: Locale(identifier: "en")), "seven")
        XCTAssertEqual(NumberWords.word(for: 7, locale: Locale(identifier: "es")), "siete")
        XCTAssertEqual(NumberWords.word(for: 7, locale: Locale(identifier: "fr")), "sept")
        XCTAssertEqual(NumberWords.word(for: 7, locale: Locale(identifier: "zh-Hans")), "七")
        XCTAssertNotEqual(NumberWords.word(for: 7, locale: Locale(identifier: "ar")), "seven")
        XCTAssertNotEqual(NumberWords.word(for: 7, locale: Locale(identifier: "hi")), "seven")
        XCTAssertEqual(NumberWords.number(for: "siete", locale: Locale(identifier: "es")), 7)
    }

    func testInfoPlistPrivacyStringIsTranslated() throws {
        let english = Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") as? String
        XCTAssertNotNil(english)
        for language in Self.languages {
            let value = try bundle(for: language).localizedString(forKey: "NSMicrophoneUsageDescription", value: "⚠️missing",
                                                                  table: "InfoPlist")
            XCTAssertNotEqual(value, "⚠️missing", "\(language) has no microphone permission text")
            XCTAssertNotEqual(value, english, "\(language) left the microphone permission text in English")
        }
    }

    func testEveryAppLanguageHasATranslationBundle() throws {
        for language in AppLanguage.allCases where language != .english {
            let code = language == .chinese ? "zh-Hans" : language.rawValue
            XCTAssertNotNil(Bundle.main.path(forResource: code, ofType: "lproj"), "\(language) has no lproj")
        }
    }
}
