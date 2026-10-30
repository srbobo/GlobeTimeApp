import Foundation

/// The quick "meet the country" card shown on every land spin: flag, capital, and how to say hello.
struct CountryOverview: Codable, Hashable, Sendable {
    struct Greeting: Codable, Hashable, Sendable {
        /// The greeting in Latin letters, e.g. "Bonjour" or "Konnichiwa".
        let word: String
        /// The language it is in, e.g. "French".
        let language: String
        /// A sound-it-out spelling with the loud part in capitals, e.g. "bohn-ZHOOR". Nil for English "Hello".
        let sayIt: String?
        /// The greeting in its own alphabet when that is not the Latin one, e.g. "こんにちは".
        let script: String?
    }

    /// Catalog id of the country, e.g. "country-fra".
    let id: String
    /// ISO 3166-1 alpha-2 code, drawn as an emoji flag. Nil when there is no flag emoji (e.g. Somaliland).
    let flag: String?
    /// Usually one city; a few countries have two or three. Empty when the capital is disputed.
    let capitals: [String]
    let hello: Greeting?

    /// "🇫🇷" for "FR": each letter maps to its Unicode regional indicator symbol.
    var flagEmoji: String? {
        guard let flag, flag.count == 2 else { return nil }
        var scalars = String.UnicodeScalarView()
        for letter in flag.uppercased().unicodeScalars {
            guard ("A"..."Z").contains(letter),
                  let indicator = Unicode.Scalar(0x1F1E6 + letter.value - 0x41) else { return nil }
            scalars.append(indicator)
        }
        return String(scalars)
    }

    var capitalTitle: String {
        capitals.count > 1 ? "Capitals" : "Capital"
    }

    /// "Paris", "Sucre and La Paz", "Pretoria, Cape Town, and Bloemfontein".
    var capitalText: String? {
        switch capitals.count {
        case 0: return nil
        case 1: return capitals[0]
        case 2: return "\(capitals[0]) and \(capitals[1])"
        default: return capitals.dropLast().joined(separator: ", ") + ", and " + (capitals.last ?? "")
        }
    }
}

/// Every country overview, keyed by catalog id. Loaded from `Resources/Geo/country_overviews.json`.
struct CountryOverviewBook: Sendable {
    let overviews: [String: CountryOverview]

    init(overviews: [CountryOverview] = []) {
        self.overviews = Dictionary(overviews.map { ($0.id, $0) }) { first, _ in first }
    }

    subscript(id: String) -> CountryOverview? {
        overviews[id]
    }

    var count: Int { overviews.count }

    /// The overview for a land spin; nil for water or a place with no country.
    func overview(for landing: Landing) -> CountryOverview? {
        guard !landing.isWater, let country = landing.entry(for: .country) else { return nil }
        return overviews[country.id]
    }

    private struct File: Decodable {
        let countries: [CountryOverview]
    }

    static func load(from data: Data) throws -> CountryOverviewBook {
        CountryOverviewBook(overviews: try JSONDecoder().decode(File.self, from: data).countries)
    }

    static func load(from bundle: Bundle) throws -> CountryOverviewBook {
        guard let url = bundle.url(forResource: "country_overviews", withExtension: "json") else {
            throw WorldAtlas.LoadError.missingResource("country_overviews.json")
        }
        return try load(from: Data(contentsOf: url))
    }
}
