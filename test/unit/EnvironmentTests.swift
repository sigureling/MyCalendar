import CoreLocation
import Foundation
import Testing
@testable import MyCalCore

@Suite struct SolarAndWeatherTests {
    private func nightFollowsSunset() {
        #expect(Solar.isNight(minute: 17 * 60, sunset: 16 * 60 + 30))
        #expect(!Solar.isNight(minute: 16 * 60, sunset: 16 * 60 + 30))
        #expect(!Solar.isNight(minute: 17 * 60, sunset: nil))
        #expect(Solar.isNight(minute: 18 * 60, sunset: nil))
    }

    private func calendar(_ zone: String) -> Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: zone)!
        return value
    }

    @Test func londonSunriseAndSunset() throws {
        let cal = calendar("Europe/London")
        for (month, day, rise, set) in [(6, 21, (4, 43), (21, 21)), (12, 21, (8, 3), (15, 53)),
                                        (3, 29, (6, 42), (19, 29))] {
            let date = cal.date(from: DateComponents(year: 2026, month: month, day: day))!
            let events = try #require(Solar.events(on: date, latitude: 51.5074, longitude: -0.1278, calendar: cal))
            for (event, expected) in [(events.sunrise, rise), (events.sunset, set)] {
                guard case .time(let time) = event else { Issue.record("应有日月事件"); continue }
                let parts = cal.dateComponents([.hour, .minute], from: time)
                #expect(abs(parts.hour! * 60 + parts.minute! - expected.0 * 60 - expected.1) <= 1)
            }
        }
        nightFollowsSunset()
        polarAndInvalid()
    }

    private func polarAndInvalid() {
        let cal = calendar("Europe/Oslo")
        let summer = cal.date(from: DateComponents(year: 2026, month: 6, day: 21))!
        let winter = cal.date(from: DateComponents(year: 2026, month: 12, day: 21))!
        #expect(Solar.events(on: summer, latitude: 69.65, longitude: 18.96, calendar: cal)?.sunset == .polarDay)
        #expect(Solar.events(on: winter, latitude: 69.65, longitude: 18.96, calendar: cal)?.sunrise == .polarNight)
        #expect(Solar.events(on: summer, latitude: .nan, longitude: 0, calendar: cal) == nil)
        #expect(Solar.events(on: summer, latitude: 91, longitude: 0, calendar: cal) == nil)
    }

    static let sample = Data(#"{"daily":{"time":["2026-10-30","2026-10-31","2026-11-01","2026-11-02"],"weather_code":[61,75,null,200]}}"#.utf8)

    @Test func weatherDecodesCodesCurrentAndQuery() throws {
        #expect(try WeatherForecast.decode(Self.sample) == ["2026-10-30": .rain, "2026-10-31": .snow])
        #expect(WeatherKind(code: 0) == .clear && WeatherKind(code: 2) == .partly)
        #expect(WeatherKind(code: 3) == .cloud && WeatherKind(code: 45) == .fog)
        #expect(WeatherKind(code: -1) == nil)
        #expect(try WeatherForecast.decode(Data(#"{"daily":{"time":["2026-02-31"],"weather_code":[61]}}"#.utf8)).isEmpty)
        #expect(throws: (any Error).self) { try WeatherForecast.decode(Data()) }

        func decode(_ current: String) throws -> [String: WeatherKind] {
            let daily = #"{"daily":{"time":["2026-10-30","2026-10-31"],"weather_code":[45,45]},"current":"#
            return try WeatherForecast.decode(Data((daily + current + "}").utf8))
        }
        #expect(try decode(#"{"time":"2026-10-30T13:15","weather_code":0}"#)
                == ["2026-10-30": .clear, "2026-10-31": .fog])
        #expect(try decode(#"{"time":"2026-10-29T23:45","weather_code":0}"#)["2026-10-30"] == .fog)

        let url = WeatherForecast.url(latitude: 51.5, longitude: -0.12,
                                      timeZone: TimeZone(identifier: "Europe/London")!)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
        #expect(items.contains(URLQueryItem(name: "forecast_days", value: "16")))
        #expect(items.contains(URLQueryItem(name: "timezone", value: "Europe/London")))
        #expect(!url.absoluteString.contains("apikey"))
    }
}

@Suite @MainActor struct EnvironmentProviderTests {
    final class Source: PositionSource {
        var requests = 0
        var completion: ((CLLocationCoordinate2D?) -> Void)?
        func start(_ completion: @escaping (CLLocationCoordinate2D?) -> Void) {
            requests += 1
            self.completion = completion
        }
    }

    @Test func viewedDayUsesItsSunButTodaysNight() {
        let provider = EnvironmentProvider.preview()
        let now = Dates.calendar.date(byAdding: .hour, value: 10, to: testDate("2026-10-30"))!
        let today = provider.dayEnvironment(dayKey: "2026-10-30", now: now)
        let other = provider.dayEnvironment(dayKey: "2026-11-15", now: now)
        #expect(today.sun == provider.sunTimes(dayKey: "2026-10-30"))
        #expect(other.sun == provider.sunTimes(dayKey: "2026-11-15"))
        #expect(today.night == other.night)
    }

    @Test func onePositionRequestAndDailyFetch() async {
        let source = Source()
        var requests = 0
        let provider = EnvironmentProvider(source: source) { _ in
            requests += 1
            return SolarAndWeatherTests.sample
        }
        provider.start(dayKey: "2026-10-30")
        provider.start(dayKey: "2026-10-30")
        source.completion?(CLLocationCoordinate2D(latitude: 51.5, longitude: -0.12))
        #expect(await waitUntil { provider.fetchedAt != nil })
        provider.refresh(dayKey: "2026-10-30")
        #expect(source.requests == 1 && requests == 1)
        #expect(provider.weather["2026-10-30"] == .rain)
        provider.refresh(dayKey: "2026-10-31")
        #expect(provider.weather["2026-10-30"] == nil)
        #expect(await waitUntil { requests == 2 })
        #expect(source.requests == 1, "只定位一次")
        await deniedPositionStaysQuiet()
    }

    private func deniedPositionStaysQuiet() async {
        let source = Source()
        var requests = 0
        let provider = EnvironmentProvider(source: source) { _ in
            requests += 1
            throw URLError(.notConnectedToInternet)
        }
        provider.start(dayKey: "2026-10-30")
        source.completion?(nil)
        provider.refresh(dayKey: "2026-10-31")
        #expect(source.requests == 1 && requests == 0)
        #expect(provider.sunTimes(dayKey: "2026-10-30").sunset == nil)
        #expect(provider.weather.isEmpty)
    }

    @Test func oldResponseCannotOverwriteNewDay() async {
        let source = Source()
        var pending: [CheckedContinuation<Data, any Error>] = []
        let provider = EnvironmentProvider(source: source) { _ in
            try await withCheckedThrowingContinuation { pending.append($0) }
        }
        provider.start(dayKey: "2026-10-30")
        source.completion?(CLLocationCoordinate2D(latitude: 51.5, longitude: -0.12))
        #expect(await waitUntil { pending.count == 1 })
        provider.refresh(dayKey: "2026-10-31")
        #expect(await waitUntil { pending.count == 2 })
        guard pending.count == 2 else { return }
        pending[1].resume(returning: SolarAndWeatherTests.sample)
        #expect(await waitUntil { provider.fetchedAt != nil })
        pending[0].resume(returning: Data(#"{"daily":{"time":["2026-10-31"],"weather_code":[0]}}"#.utf8))
        await Task.yield()
        #expect(provider.weather["2026-10-31"] == .snow)
        #expect(provider.weather["2026-10-30"] == nil)
    }
}
