import CoreLocation
import FeatureKit

@MainActor
final class CountryLookup {
    private let geocoder = CLGeocoder()
    private var attempted = Set<UUID>()
    private var task: Task<Void, Never>?
    private var needsRerun = false

    func fillMissing(in store: TravelStore) {
        guard task == nil else {
            needsRerun = true
            return
        }
        task = Task { [weak self, weak store] in
            guard let store else { return }
            while !Task.isCancelled {
                await self?.run(store)
                guard let self, !Task.isCancelled else { return }
                if self.needsRerun {
                    self.needsRerun = false
                    continue
                }
                break
            }
            if !Task.isCancelled { self?.task = nil }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        needsRerun = false
        geocoder.cancelGeocode()
    }

    private func run(_ store: TravelStore) async {
        while !Task.isCancelled,
              let place = store.places.first(where: { PlaceGrouping.needsLookup($0) && !attempted.contains($0.id) }) {
            attempted.insert(place.id)
            let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
            guard !Task.isCancelled,
                  let mark = try? await geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_GB")).first,
                  let code = PlaceGrouping.normalizedCountry(mark.isoCountryCode) else {
                if Task.isCancelled { return }
                DebugLog.log("旅行：国家识别失败：\(place.name)")
                continue
            }
            guard !Task.isCancelled else { return }
            store.setCountry(of: place.id, countryCode: code,
                             region: PlaceGrouping.normalizedUKRegion(mark.administrativeArea, countryCode: code))
        }
        attempted.formIntersection(Set(store.places.map(\.id)))
    }
}
