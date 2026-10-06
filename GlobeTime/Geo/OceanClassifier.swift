import Foundation

/// Rule-of-thumb ocean lookup used only when a point falls outside every
/// ocean polygon (tiny gaps between Natural Earth shapes). Boundaries follow
/// the common "five oceans" convention and are deliberately approximate.
enum OceanClassifier {
    static let pacific = "ocean-pacific"
    static let atlantic = "ocean-atlantic"
    static let indian = "ocean-indian"
    static let arctic = "ocean-arctic"
    static let southern = "ocean-southern"

    static func oceanId(for coordinate: GeoCoordinate) -> String {
        let lat = coordinate.latitude
        let lon = coordinate.longitude

        if lat < -60 { return southern }
        if lat > 66.5 { return arctic }

        // Between the tip of Africa (20°E) and Tasmania (146.5°E).
        if lon >= 20 && lon < 146.5 {
            if lat < -8 { return indian }
            if lon < 100 && lat < 30 { return indian }
            if lon < 45 { return atlantic } // Eastern Mediterranean and Black Sea
            return pacific
        }

        // East of Australia, or the open Pacific west of the Americas.
        if lon >= 146.5 || lon < -100 { return pacific }

        // Between Mexico (100°W) and the Caribbean's eastern edge (70°W).
        if lon < -70 {
            return lat >= 8 ? atlantic : pacific
        }
        return atlantic
    }
}
