import Foundation

enum Solar {
    enum Event: Equatable, Sendable {
        case time(Date), polarDay, polarNight

        func minute(calendar: Calendar) -> Int? {
            guard case .time(let date) = self else { return nil }
            let p = calendar.dateComponents([.hour, .minute], from: date.addingTimeInterval(30))
            return p.hour! * 60 + p.minute!
        }
    }

    static func isNight(minute: Int, sunset: Int?) -> Bool {
        minute < 6 * 60 || minute >= (sunset ?? 18 * 60)
    }

    private static let utc: Calendar = {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return utc
    }()

    static func events(on date: Date, latitude: Double, longitude: Double, calendar: Calendar) -> (sunrise: Event, sunset: Event)? {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180,
              let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) else { return nil }
        let parts = calendar.dateComponents([.year, .month, .day], from: noon)
        guard let civilMidnight = utc.date(from: parts) else { return nil }
        let dayShift = Int(((longitude - Double(calendar.timeZone.secondsFromGMT(for: noon)) / 240) / 360).rounded())
        guard let midnight = utc.date(byAdding: .day, value: dayShift, to: civilMidnight) else { return nil }
        return (event(midnight: midnight, latitude: latitude, longitude: longitude, rising: true),
                event(midnight: midnight, latitude: latitude, longitude: longitude, rising: false))
    }

    private static func event(midnight: Date, latitude: Double, longitude: Double, rising: Bool) -> Event {
        var minutes = (rising ? 6 * 60 : 18 * 60) - 4 * longitude
        let lat = latitude * .pi / 180
        for _ in 0..<3 {
            let t = (midnight.addingTimeInterval(minutes * 60).timeIntervalSince1970 / 86400 + 2440587.5 - 2451545) / 36525
            let (declination, equation) = position(t)
            let cosine = (cos(90.833 * .pi / 180) - sin(lat) * sin(declination))
                / (cos(lat) * cos(declination))
            if cosine < -1 { return .polarDay }
            if cosine > 1 { return .polarNight }
            let hourAngle = 4 * acos(cosine) * 180 / .pi
            minutes = 720 - 4 * longitude - equation + (rising ? -hourAngle : hourAngle)
        }
        return .time(midnight.addingTimeInterval(minutes * 60))
    }

    private static func position(_ t: Double) -> (Double, Double) {
        let radians = Double.pi / 180
        let l = (280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360)
        let m = (357.52911 + t * (35999.05029 - 0.0001537 * t)) * radians
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
        let center = sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * m) * (0.019993 - 0.000101 * t) + sin(3 * m) * 0.000289
        let omega = (125.04 - 1934.136 * t) * radians
        let apparent = (l + center - 0.00569 - 0.00478 * sin(omega)) * radians
        let obliquity = (23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60 + 0.00256 * cos(omega)) * radians
        let declination = asin(sin(obliquity) * sin(apparent))
        let y = pow(tan(obliquity / 2), 2)
        let lr = l * radians
        let equation = 4 * 180 / .pi * (y * sin(2 * lr) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * lr) - 0.5 * y * y * sin(4 * lr)
            - 1.25 * e * e * sin(2 * m))
        return (declination, equation)
    }
}
