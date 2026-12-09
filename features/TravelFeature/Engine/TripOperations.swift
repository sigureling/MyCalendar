import Foundation

@MainActor
extension TravelStore {
    func stats(for tripID: UUID) -> TripStats? {
        guard let trip = trip(tripID) else { return nil }
        let items = itinerary(in: tripID)
        let placeByStop = Dictionary(items.map { ($0.stop.id, $0.place) }, uniquingKeysWith: { a, _ in a })
        let segments = activeSegments(in: tripID)
        let totalKm = segments.reduce(0.0) { sum, segment in
            guard let a = placeByStop[segment.fromStopID], let b = placeByStop[segment.toStopID] else { return sum }
            return sum + Geo.distanceKm(a, b)
        }
        var countries: [String] = []
        for item in items {
            if let code = item.place.countryCode, !countries.contains(code) { countries.append(code) }
        }
        var modes: [TransportMode?: Int] = [:]
        for segment in segments { modes[segment.mode, default: 0] += 1 }
        let nights = max(trip.spanNights ?? 0, trip.plannedNights)
        let lodged = trip.lodging.keys.filter { $0 >= 0 && $0 < nights }.count
        return TripStats(stopCount: trip.stops.count, plannedNights: trip.plannedNights, spanNights: trip.spanNights,
                         totalKm: totalKm, countries: countries,
                         modeCounts: modes, lodgedNights: lodged)
    }

    @discardableResult
    func adjustNights(of stopID: UUID, by delta: Int, in tripID: UUID) -> Bool {
        guard var stop = stop(stopID, in: tripID) else { return false }
        let nights = min(Stop.maxNights, max(0, stop.nights + delta))
        guard nights != stop.nights else { return false }
        stop.nights = nights
        updateStop(stop, in: tripID)
        return true
    }

    @discardableResult
    func fitEndDateToPlan(_ tripID: UUID) -> Bool {
        guard var trip = trip(tripID), let start = trip.startDate,
              let end = Calendar.current.date(byAdding: .day, value: trip.plannedNights, to: start),
              trip.endDate != end else { return false }
        trip.endDate = end
        updateTrip(trip)
        return true
    }
}
