import EventKit
import Foundation

@MainActor
final class HolidayProvider: ObservableObject {
    @Published private(set) var marks: [String: HolidayMark] = [:]

    private var store: EKEventStore?
    private var authorized = false
    private var currentRange: (start: Date, end: Date)?
    private var observer: NSObjectProtocol?

    func activate() {
        let s = EKEventStore()
        store = s
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            authorized = true
            observeChanges()
        case .notDetermined:
            s.requestFullAccessToEvents { [weak self] granted, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.authorized = granted
                    if granted {
                        self.observeChanges()
                        self.reload()
                    }
                }
            }
        default:
            authorized = false
        }
    }

    static nonisolated func isHolidayCalendar(title: String) -> Bool {
        ["假日", "假期", "节日", "Holiday"].contains { title.localizedCaseInsensitiveContains($0) }
    }

    func load(from start: Date, to end: Date) {
        let newRange = (Dates.startOfDay(start), Dates.startOfDay(end))
        if let cur = currentRange, cur.start == newRange.0, cur.end == newRange.1 { return }
        currentRange = newRange
        reload()
    }

    private func observeChanges() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reload() }
        }
    }

    private func reload() {
        guard authorized, let store, let range = currentRange else { return }
        let calendars = store.calendars(for: .event).filter { HolidayProvider.isHolidayCalendar(title: $0.title) }
        guard !calendars.isEmpty else {
            if !marks.isEmpty { marks = [:] }
            return
        }
        let end = Dates.calendar.date(byAdding: .day, value: 1, to: range.end) ?? range.end
        let predicate = store.predicateForEvents(withStart: range.start, end: end, calendars: calendars)
        let events = store.events(matching: predicate)

        var result: [String: HolidayMark] = [:]
        for event in events {
            let title = (event.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let isWorkday = title.contains("班")
            var day = Dates.startOfDay(max(event.startDate, range.start))
            let last = min(event.endDate, end)
            while day < last {
                let key = Dates.key(day)
                if result[key]?.isWorkday != true || isWorkday {
                    result[key] = HolidayMark(title: title, isWorkday: isWorkday)
                }
                guard let next = Dates.calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        if result != marks { marks = result }
    }
}
