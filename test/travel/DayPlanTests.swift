import Foundation
import Testing
@testable import TravelFeature

@MainActor
struct DayPlanTests {
    func trip(_ nights: [Int] = [2, 3, 2]) -> Trip {
        Trip(name: "T", stops: nights.map { Stop(placeID: UUID(), nights: $0) })
    }

    func moved(_ t: Trip, _ index: Int, toDay day: Int, before: Int? = nil) -> Trip {
        var t = t
        t.place(t.stops[index], onDay: day, before: before.map { t.stops[$0].id })
        return t
    }

    @Test func placingOnADayReflowsNights() {
        let t = trip()
        #expect(moved(t, 1, toDay: 3).stops.map(\.nights) == [3, 2, 2])
        #expect(moved(t, 1, toDay: 1).stops.map(\.nights) == [1, 4, 2])
        #expect(moved(t, 2, toDay: 6).stops.map(\.nights) == [2, 4, 1])
        let past = moved(t, 1, toDay: 6)
        #expect(past.stops.map(\.id) == [t.stops[0].id, t.stops[2].id, t.stops[1].id] && past.stops.map(\.nights) == [5, 1, 1])
        let front = moved(t, 0, toDay: 3)
        #expect(front.stops.map(\.id) == [t.stops[1].id, t.stops[0].id, t.stops[2].id] && front.stops.map(\.nights) == [3, 2, 2])
        #expect(moved(t, 2, toDay: 2).stops.map(\.nights) == [2, 0, 5])
        let before = moved(t, 2, toDay: 2, before: 1)
        #expect(before.stops.map(\.id) == [t.stops[0].id, t.stops[2].id, t.stops[1].id] && before.stops.map(\.nights) == [2, 0, 5])
        #expect(moved(t, 2, toDay: 9).stops.map(\.nights) == [2, 7, 1])
        var empty = Trip(name: "T")
        do { let changed = empty.place(Stop(placeID: UUID()), onDay: 0); #expect(changed) }
        #expect(empty.stops.map(\.nights) == [1])
    }

    @Test func timelineChainsStops() {
        let start = Calendar.current.date(from: DateComponents(year: 2027, month: 6, day: 1))!
        let p = UUID()
        let trip = Trip(name: "t", startDate: start, endDate: Calendar.current.date(byAdding: .day, value: 6, to: start),
                        stops: [Stop(placeID: p, nights: 2), Stop(placeID: p, nights: 0), Stop(placeID: p, nights: 3)])
        #expect(trip.timeline.map(\.startDay) == [0, 2, 2])
        #expect(trip.plannedNights == 5 && trip.spanNights == 6)
        #expect(Fmt.stay(trip.timeline[0], in: trip) == "6月1日–6月3日 · 2 晚")
        #expect(Fmt.stay(trip.timeline[1], in: trip) == "6月3日 · 当天")
        var undated = trip
        undated.startDate = nil
        #expect(undated.spanNights == nil)
        #expect(Fmt.stay(undated.timeline[2], in: undated) == "第 3–6 天 · 3 晚")
        #expect(Fmt.shortTripRange(start: trip.startDate, end: trip.endDate) == "6月1日–6月7日")
        #expect(Fmt.shortTripRange(start: nil, end: nil) == nil)
    }

    @Test func displayedNightsCoversSpanAndPlan() {
        var t = trip()
        #expect(t.displayedNights == 7)
        t.startDate = Calendar.current.date(from: DateComponents(year: 2027, month: 5, day: 1))
        t.endDate = Calendar.current.date(from: DateComponents(year: 2027, month: 5, day: 11))
        #expect(t.displayedNights == 10)
        #expect(Fmt.compactDay(0, in: t) == "5/1 周六")
        #expect(Fmt.compactDay(0, in: trip()) == "D1")
    }

    @Test func storeDropAndLodging() throws {
        let store = TravelStore(fileURL: nil)
        let a = store.addPlace(Place(name: "A", latitude: 1, longitude: 1))
        let b = store.addPlace(Place(name: "B", latitude: 2, longitude: 2))
        let trip = store.createTrip(name: "T", placeIDs: [a.id, b.id])
        #expect(store.trip(trip.id)?.stops.map(\.nights) == [1, 1])
        let c = store.addPlace(Place(name: "C", latitude: 3, longitude: 3))
        let stop = try #require(store.addStop(placeID: c.id, toDay: 1, in: trip.id))
        #expect(store.trip(trip.id)?.stops.map(\.placeID) == [a.id, b.id, c.id])
        #expect(store.trip(trip.id)?.stops.map(\.nights) == [1, 0, 1])
        store.moveStop(stop.id, toDay: 0, in: trip.id)
        #expect(store.trip(trip.id)?.stops.map(\.placeID) == [a.id, c.id, b.id])
        #expect(store.trip(trip.id)?.stops.map(\.nights) == [0, 1, 1])

        store.setLodging("Clachaig Inn", night: 1, in: trip.id)
        #expect(store.trip(trip.id)?.lodging == [1: "Clachaig Inn"])
        store.setLodging("  ", night: 1, in: trip.id)
        #expect(store.trip(trip.id)?.lodging.isEmpty == true)
    }
}
