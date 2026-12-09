import Foundation

extension AppData {
    var validationIssues: [String] {
        var issues: [String] = []
        let placeIDs = Set(places.map(\.id))
        if placeIDs.count != places.count { issues.append("存在重复的地点 ID") }
        for place in places {
            if !(-90...90).contains(place.latitude) || !(-180...180).contains(place.longitude) {
                issues.append("地点“\(place.name)”坐标超出范围")
            }
        }
        if Set(trips.map(\.id)).count != trips.count { issues.append("存在重复的旅行 ID") }
        for trip in trips {
            if let s = trip.startDate, let e = trip.endDate, e < s {
                issues.append("旅行“\(trip.name)”结束日期早于开始日期")
            }
            let missing = trip.stops.filter { !placeIDs.contains($0.placeID) }.count
            if missing > 0 { issues.append("旅行“\(trip.name)”有 \(missing) 站引用了不存在的地点") }
            let invalidNights = trip.stops.filter { !(0...Stop.maxNights).contains($0.nights) }.count
            if invalidNights > 0 { issues.append("旅行“\(trip.name)”有 \(invalidNights) 站的停留晚数不在 0–\(Stop.maxNights)") }
            let stopIDs = Set(trip.stops.map(\.id))
            if stopIDs.count != trip.stops.count { issues.append("旅行“\(trip.name)”存在重复的站点 ID") }
            let orphan = trip.segments.filter { !stopIDs.contains($0.fromStopID) || !stopIDs.contains($0.toStopID) }.count
            if orphan > 0 { issues.append("旅行“\(trip.name)”有 \(orphan) 个路线段引用了不存在的站点") }
            if trip.lodging.keys.contains(where: { $0 < 0 }) { issues.append("旅行“\(trip.name)”存在负数的住宿晚数") }
        }
        return issues
    }
}
