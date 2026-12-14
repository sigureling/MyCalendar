import Foundation
import PDFKit
import Testing
@testable import TravelFeature

@MainActor
struct TravelStoreTests {
    func place(_ name: String) -> Place { Place(name: name, latitude: 51.5, longitude: -0.12) }

    func tempDir() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("mytravel-test-\(UUID().uuidString)")
    }

    @Test func placesAreSharedByTripsAndOutliveTheirStops() throws {
        let store = TravelStore(fileURL: nil)
        let a = store.createTrip(name: "A"), b = store.createTrip(name: "B")
        let london = store.addPlace(place("London")), paris = store.addPlace(place("Paris"))
        #expect((store.tripsByPlace[london.id] ?? []).isEmpty)

        var s1 = try #require(store.addStop(placeID: london.id, to: a.id))
        var s2 = try #require(store.addStop(placeID: london.id, to: b.id))
        s1.nights = 3; s1.notes = "博物馆"; s2.nights = 0
        store.updateStop(s1, in: a.id); store.updateStop(s2, in: b.id)
        #expect((store.tripsByPlace[london.id] ?? []).map(\.name) == ["A", "B"])
        #expect(store.stop(s1.id, in: a.id)?.nights == 3 && store.stop(s1.id, in: a.id)?.notes == "博物馆")
        #expect(store.stop(s2.id, in: b.id)?.nights == 0)

        let mid = try #require(store.addStop(placeID: paris.id, to: a.id))
        let back = try #require(store.addStop(placeID: london.id, to: a.id))
        store.updateSegment(SegmentKey(tripID: a.id, fromStopID: s1.id, toStopID: mid.id), mode: .train, notes: "去")
        store.updateSegment(SegmentKey(tripID: a.id, fromStopID: mid.id, toStopID: back.id), mode: .flight, notes: "回")
        #expect(store.activeSegments(in: a.id).map(\.mode) == [.train, .flight])
        #expect(store.tripsByPlace[london.id]?.count == 2 && store.placeIDsInTrips == [london.id, paris.id])

        store.removeStop(s2.id, from: b.id)
        #expect(store.trip(b.id)?.stops.isEmpty == true && (store.tripsByPlace[london.id] ?? []).count == 1)
        store.addPlace(place("C"), to: b.id)
        store.deleteTrip(b.id)
        #expect(store.trips.count == 1 && store.places.count == 3)

        store.deletePlace(paris.id)
        #expect(store.place(paris.id) == nil && store.trip(a.id)?.stops.map(\.id) == [s1.id, back.id])
        #expect(store.trip(a.id)?.segments.isEmpty == true && store.snapshot.validationIssues.isEmpty)

        let drawn = store.createTrip(name: "连线", placeIDs: [london.id, UUID(), london.id])
        #expect(store.itinerary(in: drawn.id).map(\.place.name) == ["London", "London"])
    }

    @Test func segmentsFollowReorderingAndClearWhenEmpty() throws {
        let store = TravelStore(fileURL: nil)
        let trip = store.createTrip()
        let london = try #require(store.addPlace(place("London"), to: trip.id))
        let paris = try #require(store.addPlace(place("Paris"), to: trip.id))
        let rome = try #require(store.addPlace(place("Rome"), to: trip.id))
        let first = SegmentKey(tripID: trip.id, fromStopID: london.id, toStopID: paris.id)
        store.updateSegment(first, mode: nil, notes: "")
        #expect(store.trip(trip.id)?.segments.isEmpty == true)
        store.updateSegment(first, mode: .train, notes: "欧洲之星")
        store.updateSegment(SegmentKey(tripID: trip.id, fromStopID: paris.id, toStopID: rome.id), mode: .flight, notes: "")
        #expect(store.activeSegments(in: trip.id).map(\.mode) == [.train, .flight])

        store.moveStop(rome.id, toDay: 0, before: london.id, in: trip.id)
        #expect(store.itinerary(in: trip.id).map(\.place.name) == ["Rome", "London", "Paris"])
        let segments = store.activeSegments(in: trip.id)
        #expect(segments[0].mode == nil && segments[1].mode == .train && segments[1].notes == "欧洲之星")
        store.moveStop(rome.id, toDay: 2, in: trip.id)
        #expect(store.activeSegments(in: trip.id).map(\.mode) == [.train, .flight])
        let reversed = store.segment(for: SegmentKey(tripID: trip.id, fromStopID: paris.id, toStopID: london.id))
        #expect(reversed?.mode == .train && reversed?.notes == "欧洲之星")

        store.updateSegment(first, mode: nil, notes: "")
        #expect(store.trip(trip.id)?.segments.count == 1)
    }

    @Test func stopPlacementAndLodging() throws {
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

    @Test func fileRoundTripsSavesLaterAndNeverOverwritesBadData() async throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("data.json")
        let store = TravelStore(fileURL: url, saveDelay: .milliseconds(5))
        let trip = store.createTrip(name: "英国之行")
        var stop = try #require(store.addPlace(place("Edinburgh"), to: trip.id))
        stop.nights = 3
        store.updateStop(stop, in: trip.id)
        var updated = try #require(store.trip(trip.id))
        updated.startDate = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        store.updateTrip(updated)
        var saved = false
        for _ in 0..<100 where !saved {
            saved = (try? TravelStore.readData(at: url))?.trips.first?.name == "英国之行"
            if !saved { try await Task.sleep(for: .milliseconds(2)) }
        }
        #expect(saved)
        #expect(TravelStore(fileURL: url).snapshot == store.snapshot)

        let present = Place(name: "A", latitude: 1, longitude: 1)
        let partial = AppData(places: [present], trips: [Trip(name: "T", stops: [Stop(placeID: present.id), Stop(placeID: UUID())])])
        try TravelStore.writeData(partial, to: url)
        let reloaded = TravelStore(fileURL: url)
        #expect(reloaded.itinerary(in: partial.trips[0].id).map(\.place.name) == ["A"])
        #expect(reloaded.snapshot.validationIssues.contains { $0.contains("不存在的地点") })

        try Data("broken".utf8).write(to: url)
        #expect(throws: (any Error).self) { try TravelStore.readData(at: url) }
        #expect(try Data(contentsOf: url) == Data("broken".utf8))
        let recovered = TravelStore(fileURL: url)
        #expect(recovered.places.isEmpty && recovered.lastError != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).contains { $0.contains("corrupt") })
    }

    @Test func pdfPaginatesAndWorksWithoutMap() throws {
        let store = TravelStore(fileURL: nil)
        let trip = store.createTrip(name: "欧洲长线")
        var previous: Stop?
        for i in 1...12 {
            var stop = try #require(store.addPlace(place("城市 \(i)"), to: trip.id))
            stop.notes = String(repeating: "这是一段比较长的备注，用来测试换行与分页。", count: 6) + "备注 \(i)"
            stop.nights = 2
            store.updateStop(stop, in: trip.id)
            if let previous {
                store.updateSegment(SegmentKey(tripID: trip.id, fromStopID: previous.id, toStopID: stop.id), mode: .train, notes: "备注")
            }
            previous = stop
        }
        var updated = try #require(store.trip(trip.id))
        updated.startDate = Calendar.current.date(from: DateComponents(year: 2027, month: 6, day: 1))
        store.updateTrip(updated)
        let content = try #require(TripPDFContent.make(store: store, tripID: trip.id))
        #expect(content.legs.count == 11 && content.stops[1].stay == "6月3日–6月5日 · 2 晚")
        let doc = try #require(PDFDocument(data: TripPDFRenderer(content: content, mapImage: nil).render()))
        #expect(doc.pageCount > 2)
        let bounds = try #require(doc.page(at: 0)?.bounds(for: .mediaBox))
        #expect(abs(bounds.width - 595.28) < 1 && abs(bounds.height - 841.89) < 1)
        let text = doc.string ?? ""
        #expect(text.contains("城市 12") && text.contains("备注 12") && text.contains("时间安排") && text.contains("路线地图不可用"))
    }
}
