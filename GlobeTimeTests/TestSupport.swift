import Foundation
import XCTest
@testable import GlobeTime

/// Shared fixtures. The atlas is decoded once per test run (the real bundle data).
enum TestAtlas {
    static let shared: WorldAtlas = {
        do {
            return try WorldAtlas.load(from: .main)
        } catch {
            fatalError("Could not load the atlas from the app bundle: \(error)")
        }
    }()

    static var resolver: LandingResolver { LandingResolver(atlas: shared) }
}

/// Well-known coordinates used across tests.
enum Spots {
    static let paris = GeoCoordinate(latitude: 48.86, longitude: 2.35)
    static let kansas = GeoCoordinate(latitude: 38.5, longitude: -98.0)
    static let topeka = GeoCoordinate(latitude: 39.05, longitude: -95.68)
    static let sydney = GeoCoordinate(latitude: -33.87, longitude: 151.21)
    static let midPacific = GeoCoordinate(latitude: 0, longitude: -150)
    static let midAtlantic = GeoCoordinate(latitude: 30, longitude: -40)
    static let caribbean = GeoCoordinate(latitude: 15, longitude: -75)
    static let caspian = GeoCoordinate(latitude: 42, longitude: 50.5)
    static let indianOcean = GeoCoordinate(latitude: -20, longitude: 80)
    static let southernOcean = GeoCoordinate(latitude: -65, longitude: 0)
    static let arctic = GeoCoordinate(latitude: 85, longitude: 0)
    static let antarctica = GeoCoordinate(latitude: -80, longitude: 20)
    static let gulfOfGuinea = GeoCoordinate(latitude: 0, longitude: 0)
    static let nairobi = GeoCoordinate(latitude: -1.29, longitude: 36.82)
}

/// Builds a tiny `Place` with `count` distinct facts for picker and session tests.
/// With `leveled`, every fact also has starter/early/growing text, e.g. "Starter 3 is in Testland."
func makePlace(id: String = "country-test", name: String = "Testland", level: GeoLevel = .country,
               parentId: String? = "continent-europe", count: Int = Place.expectedFactCount, leveled: Bool = false) -> Place {
    let topics = FactTopic.allCases
    let facts = (0..<count).map { index in
        Fact(topic: topics[index % topics.count], text: "Fact number \(index) about \(name), which is interesting.",
             levels: leveled ? LeveledText(starter: "Starter \(index) is in \(name).",
                                           early: "Early fact \(index) is about \(name).",
                                           growing: "Growing fact \(index) is about \(name), and it is fun.") : nil)
    }
    return Place(id: id, name: name, level: level, parentId: parentId, facts: facts)
}
