import Foundation

/// Minimal GeoJSON decoding (FeatureCollection of Polygon / MultiPolygon features).
struct GeoJSONFeatureCollection<Properties: Decodable>: Decodable {
    let features: [GeoJSONFeature<Properties>]
}

struct GeoJSONFeature<Properties: Decodable>: Decodable {
    let properties: Properties
    let geometry: GeoJSONGeometry
}

enum GeoJSONGeometry: Decodable {
    case polygon([[[Double]]])
    case multiPolygon([[[[Double]]]])

    private enum CodingKeys: String, CodingKey {
        case type
        case coordinates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "Polygon":
            self = .polygon(try container.decode([[[Double]]].self, forKey: .coordinates))
        case "MultiPolygon":
            self = .multiPolygon(try container.decode([[[[Double]]]].self, forKey: .coordinates))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .type, in: container, debugDescription: "Unsupported geometry type \(type)")
        }
    }

    var shape: GeoShape {
        switch self {
        case .polygon(let rings):
            return GeoShape(polygons: [GeoJSONGeometry.polygon(from: rings)])
        case .multiPolygon(let polygons):
            return GeoShape(polygons: polygons.map(GeoJSONGeometry.polygon(from:)))
        }
    }

    private static func polygon(from rings: [[[Double]]]) -> GeoPolygon {
        let converted = rings.map { ring in
            GeoRing(points: ring.compactMap { pair in
                pair.count >= 2 ? SIMD2(pair[0], pair[1]) : nil
            })
        }
        guard let outer = converted.first else {
            return GeoPolygon(outer: GeoRing(points: []), holes: [])
        }
        return GeoPolygon(outer: outer, holes: Array(converted.dropFirst()))
    }
}

struct CountryProperties: Decodable {
    let id: String
    let name: String
    let continentId: String
    let colorIndex: Int
}

struct StateProperties: Decodable {
    let id: String
    let name: String
    let postal: String
    let countryId: String
}

struct MarineProperties: Decodable {
    let name: String
    let oceanId: String
}
