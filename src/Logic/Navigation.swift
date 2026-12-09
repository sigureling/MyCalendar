import Foundation

struct Navigation: Equatable, Sendable {
    private(set) var month: Date
    private(set) var direction = 0
    private(set) var day: String?

    init(month: Date = Date()) { self.month = month }

    mutating func goToMonth(_ date: Date) {
        day = nil
        let (from, to) = (Dates.parts(month), Dates.parts(date))
        guard (to.year, to.month) != (from.year, from.month) else { direction = 0; return }
        direction = (to.year, to.month) > (from.year, from.month) ? 1 : -1
        month = date
    }

    mutating func shiftMonth(by value: Int) {
        if let next = Dates.calendar.date(byAdding: .month, value: value, to: month) { goToMonth(next) }
    }

    mutating func openDay(_ key: String) {
        guard let date = Dates.date(fromKey: key) else { return }
        goToMonth(date)
        day = key
        direction = 1
    }

    mutating func showMonth(direction: Int) {
        day = nil
        self.direction = direction
    }
}
