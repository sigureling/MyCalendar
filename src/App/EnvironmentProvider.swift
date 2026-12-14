import FeatureKit
import Foundation
import Combine
import CoreLocation

@MainActor
final class EnvironmentProvider: ObservableObject {
    struct Position: Equatable {
        let latitude: Double
        let longitude: Double
    }

    @Published private(set) var position: Position? { didSet { sunCache = [:] } }
    @Published private(set) var weather: [String: WeatherKind] = [:]
    @Published private(set) var fetchedAt: Date? {
        didSet { weatherSuffix = fetchedAt.map { " · 天气更新于 \($0.formatted(date: .abbreviated, time: .shortened)) · Open-Meteo" } }
    }
    private var weatherSuffix: String?
    private var sunCache: [String: SunTimes] = [:]
    private let source: any PositionSource
    private let fetch: (URL) async throws -> Data
    private static let refreshInterval: TimeInterval = 30 * 60
    private let timer = OneShotTimer()
    private var started = false
    private var requestedDay: String?
    private var currentDay: String?
    private var task: Task<Void, Never>?

    init(source: any PositionSource = LocationSource(), fetch: @escaping (URL) async throws -> Data = EnvironmentProvider.download) {
        self.source = source
        self.fetch = fetch
    }

    func start(dayKey: String) {
        guard !started else { return }
        started = true
        currentDay = dayKey
        source.start { [weak self] coordinate in
            guard let self, let coordinate, CLLocationCoordinate2DIsValid(coordinate) else { return }
            self.position = Position(latitude: coordinate.latitude, longitude: coordinate.longitude)
            self.refresh(dayKey: self.currentDay ?? dayKey)
        }
    }

    func refresh(dayKey: String) {
        currentDay = dayKey
        guard position != nil, requestedDay != dayKey else { return }
        let kept = weather.filter { $0.key >= dayKey }
        if kept != weather { weather = kept }
        request(dayKey: dayKey)
    }

    private func request(dayKey: String) {
        guard let position else { return }
        requestedDay = dayKey
        armTimer()
        task?.cancel()
        let url = WeatherForecast.url(latitude: position.latitude, longitude: position.longitude, timeZone: Dates.calendar.timeZone)
        task = Task { [weak self, fetch] in
            do {
                let result = try WeatherForecast.decode(await fetch(url))
                guard !Task.isCancelled, let self, self.requestedDay == dayKey else { return }
                self.weather = result.filter { $0.key >= dayKey }
                self.fetchedAt = Date()
            } catch {
                DebugLog.log("天气暂不可用")
            }
        }
    }

    private func armTimer() {
        timer.schedule(at: Date().addingTimeInterval(Self.refreshInterval)) { [weak self] in
            guard let self, let day = self.currentDay else { return }
            self.request(dayKey: day)
        }
    }

    struct SunTimes: Equatable, Sendable {
        let sunrise: Int?
        let sunset: Int?
    }

    func sunTimes(dayKey: String) -> SunTimes {
        if let cached = sunCache[dayKey] { return cached }
        guard let position, let date = Dates.date(fromKey: dayKey) else { return SunTimes(sunrise: nil, sunset: nil) }
        let calendar = Dates.calendar
        let sun = Solar.events(on: date, latitude: position.latitude, longitude: position.longitude, calendar: calendar)
            .map { SunTimes(sunrise: $0.sunrise.minute(calendar: calendar), sunset: $0.sunset.minute(calendar: calendar)) }
            ?? SunTimes(sunrise: nil, sunset: nil)
        sunCache[dayKey] = sun
        return sun
    }

    func dayEnvironment(dayKey: String, now: Date) -> (sun: SunTimes, night: Bool) {
        let sun = sunTimes(dayKey: dayKey)
        let todayKey = Dates.key(now)
        let sunset = dayKey == todayKey ? sun.sunset : sunTimes(dayKey: todayKey).sunset
        return (sun, Solar.isNight(minute: Dates.minute(now), sunset: sunset))
    }

    func weatherHelp(dayKey: String) -> String? {
        guard let kind = weather[dayKey], let suffix = weatherSuffix else { return nil }
        return kind.label + suffix
    }

    static func preview() -> EnvironmentProvider {
        let value = EnvironmentProvider(fetch: { _ in Data(#"{"daily":{"time":[],"weather_code":[]}}"#.utf8) })
        value.started = true
        value.position = Position(latitude: 52.2053, longitude: 0.1218)
        let grid = Dates.gridParts(from: Dates.parts(Dates.now()))
        for (index, day) in grid.enumerated() {
            value.weather[day.key] = WeatherKind.allCases[index % WeatherKind.allCases.count]
        }
        value.fetchedAt = Dates.calendar.startOfDay(for: Dates.now())
        return value
    }

    private static func download(_ url: URL) async throws -> Data {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
