import Foundation
import Testing
@testable import TravelFeature

@MainActor
struct TripStatsTests {
    let london = Place(name: "London", latitude: 51.5072, longitude: -0.1276, countryCode: "GB", region: "England")
    let paris = Place(name: "Paris", latitude: 48.8566, longitude: 2.3522, countryCode: "FR")
    let edinburgh = Place(name: "Edinburgh", latitude: 55.9533, longitude: -3.1883, countryCode: "GB", region: "Scotland")

    func makeStore() -> (TravelStore, Trip) {
        let a = Stop(placeID: london.id, nights: 2), b = Stop(placeID: edinburgh.id, nights: 2),
            c = Stop(placeID: paris.id, nights: 1)
        let start = Calendar.current.date(from: DateComponents(year: 2027, month: 5, day: 1))!
        let trip = Trip(name: "T", startDate: start, endDate: Calendar.current.date(byAdding: .day, value: 7, to: start),
                        stops: [a, b, c],
                        segments: [RouteSegment(fromStopID: a.id, toStopID: b.id, mode: .train, notes: "LNER")],
                        lodging: [0: "Hotel", 1: "Hotel", 9: "outside"])
        return (TravelStore(previewData: AppData(places: [london, paris, edinburgh], trips: [trip])), trip)
    }

    @Test func statsAndDistance() throws {
        #expect(Geo.distanceKm(london, paris) > 330 && Geo.distanceKm(london, paris) < 350)
        #expect(Geo.distanceKm(london, london) == 0)
        #expect(Geo.formatKm(343.6) == "344 km")
        let (store, trip) = makeStore()
        let s = try #require(store.stats(for: trip.id))
        #expect(s.stopCount == 3 && s.plannedNights == 5 && s.spanNights == 7 && s.unplannedNights == 2)
        #expect(s.countries == ["GB", "FR"])
        #expect(abs(s.totalKm - Geo.distanceKm(london, edinburgh) - Geo.distanceKm(edinburgh, paris)) < 0.001)
        #expect(s.modeCounts[.train] == 1 && s.undecidedSegments == 1 && s.lodgedNights == 2)
    }

    @Test func adjustNightsAndFitEnd() throws {
        let (store, trip) = makeStore()
        #expect(store.adjustNights(of: trip.stops[2].id, by: 1, in: trip.id))
        #expect(store.trip(trip.id)?.plannedNights == 6)
        store.adjustNights(of: trip.stops[2].id, by: -10, in: trip.id)
        #expect(store.stop(trip.stops[2].id, in: trip.id)?.nights == 0)
        #expect(store.fitEndDateToPlan(trip.id))
        #expect(store.trip(trip.id)?.spanNights == store.trip(trip.id)?.plannedNights)
    }
}
