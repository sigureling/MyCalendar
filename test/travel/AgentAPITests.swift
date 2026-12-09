import Foundation
import Testing
@testable import TravelFeature

@MainActor
struct AgentAPITests {
    func fixture() throws -> AppData {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../test/fixtures/travel.json").standardizedFileURL
        return try TravelStore.readData(at: url)
    }

    @Test func planCreatesTripAndReusesNearbySameNamePlace() throws {
        var data = try fixture()
        let before = data
        let london = try #require(data.places.first { $0.name == "London" })
        let plan = TripPlan(name: "高地", startDate: "2027-06-01", endDate: "2027-06-04", stops: [
            PlanStop(place: PlanPlace(name: "london", latitude: 51.51, longitude: -0.13), nights: 1,
                     transportToNext: PlanTransport(mode: "train", notes: "LNER")),
            PlanStop(place: PlanPlace(name: "Glencoe", latitude: 56.68, longitude: -5.10), nights: 2,
                     notes: "Pap of Glencoe；住 Clachaig Inn"),
        ])
        let result = try AgentAPI.plan(plan, into: &data)
        #expect(data.trips.count == before.trips.count + 1)
        #expect(Array(data.trips.prefix(before.trips.count)) == before.trips)
        #expect(Array(data.places.prefix(before.places.count)) == before.places)
        #expect(data.places.count == before.places.count + 1)
        let trip = try #require(data.trips.first { $0.id == result.tripID })
        #expect(trip.stops.first?.placeID == london.id)
        #expect(trip.segments.first?.mode == .train)
        #expect(TravelDay.format(try #require(trip.endDate)) == "2027-06-04")
        #expect(trip.stops.map(\.nights) == [1, 2] && trip.stops[1].notes.contains("Clachaig"))
        #expect(data.validationIssues.isEmpty)
    }

    @Test func modifyOnlyTouchesTargetTripAndKeepsStopIDs() throws {
        var data = try fixture()
        let before = data
        let trip = data.trips[0]
        var plan = try AgentAPI.export(tripID: trip.id, from: data)
        plan.stops.swapAt(0, 1)
        plan.stops.removeLast()
        plan.stops[0].nights = 0
        plan.stops.append(PlanStop(place: PlanPlace(name: "Lake Bled", latitude: 46.3683, longitude: 14.1146)))
        let report = try AgentAPI.modify(tripID: trip.id, with: plan, data: &data)

        #expect(report.contains { $0.contains("移出 1 站") })
        #expect(Array(data.trips.dropFirst()) == Array(before.trips.dropFirst()))
        #expect(Array(data.places.prefix(before.places.count)) == before.places)
        let new = data.trips[0]
        #expect(new.stops[0].id == trip.stops[1].id && new.stops[0].nights == 0)
        #expect(new.stops[1].id == trip.stops[0].id)
        #expect(data.validationIssues.isEmpty)
    }

    @Test func exportThenModifyIsNoOp() throws {
        var data = try fixture()
        let before = data
        #expect(try TravelStore.decoder.decode(AppData.self, from: TravelStore.encoder.encode(data)) == data)
        for trip in before.trips {
            _ = try AgentAPI.modify(tripID: trip.id, with: AgentAPI.export(tripID: trip.id, from: data), data: &data)
        }
        for (a, b) in zip(before.trips, data.trips) {
            #expect(a.stops == b.stops && a.name == b.name && a.startDate == b.startDate && a.endDate == b.endDate && a.lodging == b.lodging)
            let ra = zip(a.stops, a.stops.dropFirst()).map { TravelStore.resolveSegment(in: a, from: $0.id, to: $1.id) }
            let rb = zip(b.stops, b.stops.dropFirst()).map { TravelStore.resolveSegment(in: b, from: $0.id, to: $1.id) }
            #expect(ra.map(\.mode) == rb.map(\.mode) && ra.map(\.notes) == rb.map(\.notes))
        }
        #expect(data.places == before.places)
        #expect(data.trips.map(\.segments.count) == before.trips.map(\.segments.count))
    }

    @Test func invalidPlansAreRejectedWithoutChanges() throws {
        let data = try fixture()
        let other = data.trips[1].stops[0].id
        let bad: [TripPlan] = [TripPlan(name: " ", stops: []), TripPlan(name: "x", stops: [PlanStop(stopID: other)]),
            TripPlan(name: "x", stops: [PlanStop(placeID: UUID())]),
            TripPlan(name: "x", stops: [PlanStop()]),
            TripPlan(name: "x", stops: [PlanStop(place: PlanPlace(name: "a", latitude: 99, longitude: 0))]),
            TripPlan(name: "x", startDate: "2027-06-05", endDate: "2027-06-01", stops: []),
            TripPlan(name: "x", stops: [PlanStop(placeID: data.places[0].id, nights: -1)]),
            TripPlan(name: "x", stops: [PlanStop(placeID: data.places[0].id, nights: 91)]),
            TripPlan(name: "x", stops: [PlanStop(placeID: data.places[0].id, transportToNext: PlanTransport(mode: "boat"))]),
            TripPlan(name: "x", startDate: "2027-13-01", stops: []),
            TripPlan(name: "x", stops: [], lodging: ["0": "x"]),
        ]
        for plan in bad {
            var copy = data
            #expect(throws: AgentError.self) { try AgentAPI.modify(tripID: data.trips[0].id, with: plan, data: &copy) }
            #expect(copy == data)
        }
        var copy = data
        let partial = TripPlan(name: "半途失败", stops: [PlanStop(place: PlanPlace(name: "只解析了一半的地点", latitude: 1, longitude: 1)),
            PlanStop(placeID: data.places[0].id, nights: 91),
        ])
        #expect(throws: AgentError.self) { try AgentAPI.plan(partial, into: &copy) }
        #expect(copy == data)
        #expect(throws: AgentError.self) { try AgentAPI.modify(tripID: data.trips[0].id, with: partial, data: &copy) }
        #expect(copy == data)
    }

    @Test func cliWritesFileAndRunningStoreReloads() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mytravel-agent-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("data.json")
        try TravelStore.writeData(try fixture(), to: url)
        let store = TravelStore(fileURL: url)
        #expect(store.trips.count == 2)

        let plan = #"{"name":"新计划","stops":[{"place":{"name":"Hallstatt","latitude":47.5622,"longitude":13.6493}}]}"#
        var out: [String] = []
        let dry = AgentCLI.run(["plan", "p.json", "--dry-run"], fileURL: url, readInput: { _ in Data(plan.utf8) }) { out.append($0) }
        #expect(dry == 0 && !store.reloadIfChangedExternally())
        let code = AgentCLI.run(["plan", "p.json"], fileURL: url, readInput: { _ in Data(plan.utf8) }) { out.append($0) }
        #expect(code == 0)
        #expect(store.reloadIfChangedExternally())
        #expect(store.trips.map(\.name).contains("新计划"))

        store.saveNow()
        #expect(try TravelStore.readData(at: url).trips.count == 3)
        #expect(AgentCLI.run(["modify", "不存在", "p.json"], fileURL: url, readInput: { _ in Data(plan.utf8) }) { _ in } == 1)
        #expect(AgentCLI.run(["bogus"], fileURL: url) { _ in } == 2)

        let pid = store.places[0].id
        for old in [#"{"name":"x","stops":[{"placeID":"\#(pid)","arrivalDate":"2027-06-01"}]}"#,
                    #"{"name":"x","stops":[{"placeID":"\#(pid)","cost":100}]}"#,
                    #"{"name":"x","stops":[{"placeID":"\#(pid)","accommodation":"Inn"}]}"#,
                    #"{"name":"x","stops":[{"place":{"name":"A","latitude":1,"longitude":1,"notes":"n"}}]}"#] {
            var msg = ""
            #expect(AgentCLI.run(["plan", "p.json"], fileURL: url, readInput: { _ in Data(old.utf8) }) { msg = $0 } == 1)
            #expect(msg.contains("不支持字段"))
        }
    }
}

@MainActor
struct AgentCountryTests {
    func plan(_ place: PlanPlace) -> TripPlan { TripPlan(name: "T", stops: [PlanStop(place: place)]) }

    @Test func countryAndRegionAreNormalizedOrRefused() throws {
        var data = AppData()
        _ = try AgentAPI.plan(plan(PlanPlace(name: "Glencoe", latitude: 56.68, longitude: -5.10,
                                             countryCode: "gb", region: "scotland")), into: &data)
        #expect(data.places[0].countryCode == "GB" && data.places[0].region == "Scotland")
        for bad in [PlanPlace(name: "A", latitude: 1, longitude: 1, countryCode: "France"),
                    PlanPlace(name: "A", latitude: 1, longitude: 1, countryCode: "FR", region: "Normandy"),
                    PlanPlace(name: "A", latitude: 1, longitude: 1, countryCode: "GB", region: "Cornwall")] {
            var data = AppData()
            #expect(throws: AgentError.self) { try AgentAPI.plan(plan(bad), into: &data) }
            #expect(data == AppData())
        }
    }
}
