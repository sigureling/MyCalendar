import Foundation

enum WeatherKind: String, Equatable, Sendable, CaseIterable {
    case clear, partly, cloud, fog, rain, snow, thunder

    init?(code: Int) {
        switch code {
        case 0, 1: self = .clear
        case 2: self = .partly
        case 3: self = .cloud
        case 45, 48: self = .fog
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82: self = .rain
        case 71, 73, 75, 77, 85, 86: self = .snow
        case 95, 96, 99: self = .thunder
        default: return nil
        }
    }

    var label: String {
        switch self {
        case .clear: "晴"
        case .partly: "多云"
        case .cloud: "阴"
        case .fog: "雾"
        case .rain: "雨"
        case .snow: "雪"
        case .thunder: "雷雨"
        }
    }
}

enum WeatherForecast {
    private struct Response: Decodable {
        struct Daily: Decodable {
            let time: [String]
            let weather_code: [Int?]
        }
        struct Current: Decodable {
            let time: String
            let weather_code: Int?
        }
        let daily: Daily
        let current: Current?
    }

    static func decode(_ data: Data) throws -> [String: WeatherKind] {
        let response = try JSONDecoder().decode(Response.self, from: data)
        let daily = response.daily
        guard daily.time.count == daily.weather_code.count else {
            throw CocoaError(.coderReadCorrupt)
        }
        var result: [String: WeatherKind] = [:]
        for (day, code) in zip(daily.time, daily.weather_code) {
            if let code, let kind = WeatherKind(code: code), let date = Dates.date(fromKey: day),
               Dates.key(date) == day {
                result[day] = kind
            }
        }
        if let current = response.current, let code = current.weather_code, let kind = WeatherKind(code: code) {
            let day = String(current.time.prefix(10))
            if result[day] != nil { result[day] = kind }
        }
        return result
    }

    static func url(latitude: Double, longitude: Double, timeZone: TimeZone) -> URL {
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [URLQueryItem(name: "latitude", value: String(latitude)),
                          URLQueryItem(name: "longitude", value: String(longitude)),
                          URLQueryItem(name: "daily", value: "weather_code"),
                          URLQueryItem(name: "current", value: "weather_code"),
                          URLQueryItem(name: "forecast_days", value: "16"),
                          URLQueryItem(name: "timezone", value: timeZone.identifier)]
        return url.url!
    }
}
