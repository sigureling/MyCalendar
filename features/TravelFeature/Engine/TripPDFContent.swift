import Foundation

struct TripPDFContent: Sendable {
    struct Stop: Sendable {
        var number: Int
        var name: String
        var address: String?
        var stay: String
        var lodging: [String] = []
        var notes: String
    }

    struct Timeline: Sendable {
        var items: [StopTime]
        var spanNights: Int?
        var startDate: Date?
    }

    struct Leg: Sendable {
        var modeTitle: String
        var notes: String
    }

    var title: String
    var dateRange: String
    var stats: [(label: String, value: String)]
    var timeline: Timeline?
    var stops: [Stop]
    var legs: [Leg]
    var generatedAt = Date()
}

extension TripPDFContent {
    @MainActor
    static func make(store: TravelStore, tripID: UUID) -> TripPDFContent? {
        guard let trip = store.trip(tripID) else { return nil }
        let itinerary = store.itinerary(in: tripID)
        let times = Dictionary(zip(trip.stops.map(\.id), trip.timeline), uniquingKeysWith: { a, _ in a })
        let stops = itinerary.enumerated().map { index, item in
            let time = times[item.stop.id]
            return Stop(number: index + 1, name: item.place.name, address: item.place.address,
                stay: time.map { Fmt.stay($0, in: trip) } ?? "",
                lodging: time.map { slot in
                    (slot.startDay..<slot.endDay).compactMap { night in
                        trip.lodging[night].map { "\(Fmt.dayLabel(night, in: trip))：\($0)" }
                    }
                } ?? [],
                notes: item.stop.notes
            )
        }
        let legs = store.activeSegments(in: tripID).map { Leg(modeTitle: $0.mode?.title ?? "交通方式未定", notes: $0.notes) }
        var stats: [(String, String)] = [("地点", "\(stops.count) 站"), ("已安排", "\(trip.plannedNights) 晚")]
        if let span = trip.spanNights { stats.append(("全程", "\(span + 1) 天 \(span) 晚")) }
        return TripPDFContent(title: trip.name, dateRange: Fmt.tripRange(start: trip.startDate, end: trip.endDate), stats: stats,
            timeline: trip.stops.isEmpty ? nil : Timeline(items: trip.timeline, spanNights: trip.spanNights, startDate: trip.startDate),
            stops: stops,
            legs: legs
        )
    }
}
