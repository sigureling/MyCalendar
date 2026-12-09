import Foundation

enum Geo {
    static let earthRadiusKm = 6371.0

    static func distanceKm(_ a: Place, _ b: Place) -> Double {
        distanceKm(lat1: a.latitude, lon1: a.longitude, lat2: b.latitude, lon2: b.longitude)
    }

    static func distanceKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let rad = Double.pi / 180
        let dLat = (lat2 - lat1) * rad, dLon = (lon2 - lon1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * rad) * cos(lat2 * rad) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadiusKm * asin(min(1, sqrt(h)))
    }

    static func formatKm(_ km: Double) -> String {
        km < 10 ? String(format: "%.1f km", km) : "\(Int(km.rounded()).formatted()) km"
    }

    static func flag(_ countryCode: String?) -> String? {
        guard let code = PlaceGrouping.normalizedCountry(countryCode) else { return nil }
        let scalars = code.unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }
        return String(String.UnicodeScalarView(scalars))
    }
}

struct TripStats: Equatable, Sendable {
    var stopCount: Int
    var plannedNights: Int
    var spanNights: Int?
    var totalKm: Double
    var countries: [String]
    var modeCounts: [TransportMode?: Int]
    var lodgedNights: Int

    var unplannedNights: Int? { spanNights.map { $0 - plannedNights } }
    var undecidedSegments: Int { modeCounts[nil] ?? 0 }
    var usedModes: [TransportMode] { TransportMode.allCases.filter { modeCounts[$0] != nil } }
}
