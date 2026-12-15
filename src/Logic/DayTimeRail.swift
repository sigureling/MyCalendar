import CoreGraphics

enum DayTimeRail {
    enum ResizeEdge: Sendable {
        case top, bottom
    }

    enum Period: Equatable, Sendable {
        case night, morning, afternoon, evening
    }

    static let origin = 60
    static let columnMinutes = 720
    static let midnight = 1440 - origin - columnMinutes
    static let labelClearance: CGFloat = 15

    static func slot(_ minute: Int) -> (column: Int, offset: Int) {
        let p = (minute - origin + 1440) % 1440
        return (p / columnMinutes, p % columnMinutes)
    }

    static func hour(column: Int, index: Int) -> Int { (origin + column * columnMinutes + index * 60) % 1440 }

    static func period(_ minute: Int) -> Period {
        switch minute {
        case 360..<720: .morning
        case 720..<1080: .afternoon
        case 1080..<1440: .evening
        default: .night
        }
    }

    static func y(offset: Int, height: CGFloat) -> CGFloat {
        10 + max(1, height - 20) * CGFloat(offset) / CGFloat(columnMinutes)
    }

    static let sunDesign = CGSize(width: 30, height: 20)
    static let sunTextWidth: CGFloat = 34

    static func sunScale(columnWidth: CGFloat, labelWidth: CGFloat, height: CGFloat) -> CGFloat {
        let hour = max(1, height - 20) / 12
        let byWidth = (columnWidth - labelWidth - sunTextWidth) / sunDesign.width
        let byHeight = hour * 0.85 / sunDesign.height
        return min(1.8, max(1.0, min(byWidth, byHeight)))
    }

    static func sunMinute(_ minute: Int) -> Int { (minute / 60) * 60 + 30 }

    static func sunBand(_ minute: Int) -> RailPlan.Band {
        let at = slot((minute / 60) * 60)
        return RailPlan.Band(column: at.column, top: at.offset, bottom: at.offset + 60)
    }

    static let sunCompactWidth: CGFloat = max(sunDesign.width, sunTextWidth) + 4

    static func hidesHourLabel(column: Int, index: Int, now: Int?, height: CGFloat) -> Bool {
        guard let now else { return false }
        let at = slot(now)
        return at.column == column
            && abs(y(offset: index * 60, height: height) - y(offset: at.offset, height: height)) < labelClearance
    }

    static let snap = 15

    static func offset(y: CGFloat, height: CGFloat) -> Int {
        let snapped = Int((rawMinutes(y: y, height: height) / Double(snap)).rounded()) * snap
        return min(columnMinutes, max(0, snapped))
    }

    static func span(column: Int, from y0: CGFloat, to y1: CGFloat, height: CGFloat) -> (start: Int, end: Int) {
        let a = offset(y: y0, height: height), b = offset(y: y1, height: height)
        let afterMidnight = isAfterMidnight(column: column, offset: a)
        let range = limits(column: column, afterMidnight: afterMidnight)
        var lo = max(range.lowerBound, min(a, b)), hi = min(range.upperBound, max(a, b))
        if hi - lo < snap { hi = min(range.upperBound, lo + snap); lo = hi - snap }
        return (minute(column: column, afterMidnight: afterMidnight, offset: lo),
                minute(column: column, afterMidnight: afterMidnight, offset: hi))
    }

    static func quickSpan(column: Int, y: CGFloat, height: CGFloat, duration: Int = 60) -> (start: Int, end: Int) {
        let step = 30
        let snapped = min(columnMinutes - step, max(0, Int((rawMinutes(y: y, height: height) / Double(step)).rounded(.down)) * step))
        let afterMidnight = isAfterMidnight(column: column, offset: snapped)
        let range = limits(column: column, afterMidnight: afterMidnight)
        let lo = min(range.upperBound - duration, max(range.lowerBound, snapped))
        let hi = min(range.upperBound, lo + duration)
        return (minute(column: column, afterMidnight: afterMidnight, offset: lo),
                minute(column: column, afterMidnight: afterMidnight, offset: hi))
    }

    static func movedSpan(start: Int, end: Int, column: Int, y: CGFloat, grabOffset: CGFloat, height: CGFloat) -> (start: Int, end: Int) {
        let duration = max(snap, min(1440, end - start))
        let off = offset(y: y - grabOffset, height: height)
        let afterMidnight = isAfterMidnight(column: column, offset: off)
        let rawStart = minute(column: column, afterMidnight: afterMidnight, offset: off)
        let clampedStart = min(max(0, (afterMidnight ? origin : 1440) - duration), max(0, rawStart))
        return (clampedStart, clampedStart + duration)
    }

    static func resizedSpan(start: Int, end: Int, edge: ResizeEdge, column: Int, y: CGFloat, height: CGFloat) -> (start: Int, end: Int) {
        let off = offset(y: y, height: height)
        let afterMidnight = column == 1 && start < origin
        let range = limits(column: column, afterMidnight: afterMidnight)
        let target = minute(column: column, afterMidnight: afterMidnight, offset: min(range.upperBound, max(range.lowerBound, off)))
        switch edge {
        case .top:
            return (min(end - snap, max(start < origin ? 0 : origin, target)), end)
        case .bottom:
            return (start, max(start + snap, min(start < origin ? origin : 1440, target)))
        }
    }

    private static func rawMinutes(y: CGFloat, height: CGFloat) -> Double {
        Double((y - 10) / max(1, height - 20)) * Double(columnMinutes)
    }

    private static func isAfterMidnight(column: Int, offset: Int) -> Bool {
        column == 1 && offset >= midnight
    }

    private static func limits(column: Int, afterMidnight: Bool) -> ClosedRange<Int> {
        guard column == 1 else { return 0...columnMinutes }
        return afterMidnight ? midnight...columnMinutes : 0...midnight
    }

    private static func minute(column: Int, afterMidnight: Bool, offset: Int) -> Int {
        origin + column * columnMinutes - (afterMidnight ? 1440 : 0) + offset
    }
}
