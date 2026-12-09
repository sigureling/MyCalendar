import CoreLocation
import FeatureKit

@MainActor
final class CountryLookup {
    private let geocoder = CLGeocoder()
    private var attempted = Set<UUID>()
    private var isRunning = false
    private var pending = false

    func fillMissing(in store: TravelStore) {
        if isRunning {
            pending = true
            return
        }
        isRunning = true
        Task {
            repeat {
                pending = false
                await run(store)
            } while pending
            isRunning = false
        }
    }

    private func run(_ store: TravelStore) async {
        while let place = store.places.first(where: { PlaceGrouping.needsLookup($0) && !attempted.contains($0.id) }) {
            attempted.insert(place.id)
            let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
            guard let mark = try? await geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_GB")).first,
                  let code = PlaceGrouping.normalizedCountry(mark.isoCountryCode) else {
                DebugLog.log("旅行：国家识别失败：\(place.name)")
                continue
            }
            store.setCountry(of: place.id, countryCode: code,
                             region: PlaceGrouping.normalizedUKRegion(mark.administrativeArea, countryCode: code))
        }
        attempted.formIntersection(Set(store.places.map(\.id)))
    }
}
