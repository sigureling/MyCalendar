import Foundation
import Testing
@testable import MyCalCore

func testDate(_ s: String) -> Date {
    let p = s.split(separator: "-").compactMap { Int($0) }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))!
}

func makeTempRoot() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("mycal-test-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func cleanupTempRoot(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
}

func writeData(_ data: CalendarData, to root: URL) throws {
    let url = root.appendingPathComponent("data/mycalendar.json")
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.encode().write(to: url)
}

@MainActor
func withStore(_ body: @MainActor (DataStore) throws -> Void) rethrows {
    let root = makeTempRoot()
    defer { cleanupTempRoot(root) }
    try body(DataStore(root: root))
}

@MainActor
func waitUntil(_ timeout: TimeInterval = 3, _ condition: () -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    return condition()
}

func openFileDescriptorCount() -> Int {
    (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count) ?? -1
}

func referenceGridDates(for month: Date) -> [Date] {
    let cal = Dates.calendar
    let first = cal.date(from: cal.dateComponents([.year, .month], from: month))!
    let lead = (cal.component(.weekday, from: first) + 5) % 7
    let start = cal.date(byAdding: .day, value: -lead, to: first)!
    let days = cal.range(of: .day, in: .month, for: first)!.count
    let count = lead + days > 35 ? 42 : 35
    return (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
}

func testHabitID(_ name: String) -> UUID {
    let hash = name.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    return UUID(uuidString: String(format: "00000000-0000-0000-0000-%012llX", hash & 0xFFFFFFFFFFFF))!
}
