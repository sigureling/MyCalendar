import AppKit
import FeatureKit
import SwiftUI
import Testing
@testable import MyCalCore

@MainActor
@Suite(.serialized) struct InteractionTests {
    private func pump(_ seconds: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func wait(_ timeout: TimeInterval = 0.5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            pump(0.005)
        }
        return condition()
    }

    private func send(_ window: NSWindow, _ type: NSEvent.EventType, _ point: NSPoint, clicks: Int = 1) throws {
        window.sendEvent(try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)))
        pump(0.01)
    }

    @Test func moduleWindowForwardsCommandKeysToItsHandler() throws {
        _ = NSApplication.shared
        let window = ModuleWindow("测试", size: NSSize(width: 200, height: 100), dark: nil) {}
        var received: String?
        window.onKeyEquivalent = { event in received = event.charactersIgnoringModifiers; return true }
        defer { window.onKeyEquivalent = nil }
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                                  timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                  context: nil, characters: "c", charactersIgnoringModifiers: "c", isARepeat: false, keyCode: 8))
        #expect(window.performKeyEquivalent(with: event))
        #expect(received == "c")
    }

    @Test func moduleWindowFitsAndClampsFrames() {
        let large = NSRect(x: 0, y: 0, width: 1728, height: 1080)
        let centered = ModuleWindow.fittedFrame(saved: nil, visible: large)
        #expect(centered.size == ModuleWindow.defaultSize)
        #expect(centered.midX == large.midX && centered.midY == large.midY)

        let compact = NSRect(x: 0, y: 25, width: 1024, height: 700)
        let fitted = ModuleWindow.fittedFrame(saved: nil, visible: compact)
        #expect(fitted.width == compact.width - 48 && fitted.height == compact.height - 48)

        let offscreen = NSRect(x: 2400, y: -200, width: 600, height: 400)
        let clamped = ModuleWindow.fittedFrame(saved: offscreen, visible: large)
        #expect(clamped.size == ModuleWindow.defaultMinSize)
        #expect(clamped.maxX <= large.maxX && clamped.minY >= large.minY)
    }

    @Test func oneShotTimerFiresOnceAndStopsWhenCancelled() {
        let fired = OneShotTimer()
        let cancelled = OneShotTimer()
        var count = 0
        fired.schedule(at: Date(timeIntervalSinceNow: 0.01)) { count += 1 }
        cancelled.schedule(at: Date(timeIntervalSinceNow: 0.01)) { count += 10 }
        cancelled.cancel()
        #expect(fired.isArmed && !cancelled.isArmed)
        pump(0.03)
        #expect(count == 1 && !fired.isArmed)
    }

    @Test func planControlsToggleOnlyTheirOwnItems() throws {
        _ = NSApplication.shared
        let habit = TaskItem(text: "散步")
        let store = DataStore(previewData: CalendarData(daily: [habit], backlog: [TaskItem(text: "整理")]))
        let size = NSSize(width: 700, height: Theme.planHeight)
        let layout = PlanLayout(width: size.width, spacing: Theme.sectionSpacing)
        let window = CalendarWindow(contentRect: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: size),
                                    styleMask: [.borderless], backing: .buffered, defer: false)
        window.store = store
        window.contentView = FirstMouseHostingView(rootView: PlanBarView().environmentObject(store)
            .frame(width: size.width, height: size.height))
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        pump()
        let today = NSPoint(x: layout.habit - Theme.planPaddingH - Theme.habitCellInset - 6, y: size.height - 43)
        let task = NSPoint(x: layout.habit + Theme.sectionSpacing + Theme.planPaddingH + 12, y: today.y)
        try send(window, .leftMouseDown, today)
        try send(window, .leftMouseUp, today)
        #expect(wait { store.data.dailyHistory == [store.todayKey: [habit.id.uuidString]] })
        #expect(store.data.backlog.first?.done == false)
        try send(window, .leftMouseDown, task)
        try send(window, .leftMouseUp, task)
        #expect(wait { store.data.backlog.first?.done == true })
        #expect(!store.isEditing)
        let blank = NSPoint(x: size.width - layout.backlog / 2, y: 50)
        for count in 1...2 {
            try send(window, .leftMouseDown, blank, clicks: count)
            try send(window, .leftMouseUp, blank, clicks: count)
        }
        #expect(wait { store.isEditing(.backlog) })
        #expect(store.editText == "整理\n")
    }

    @Test func compactCalendarOpensDayAndReturnsToMonth() throws {
        _ = NSApplication.shared
        let size = WindowLayout.minSize
        let store = DataStore(previewData: CalendarData(settings: AppSettings(referenceDate: "2026-08-01", style: .night)))
        store.goToMonth(testDate("2026-08-01"))
        let window = CalendarWindow.make(frame: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: size),
            store: store, holidays: HolidayProvider(), reminders: TimeBoxReminder(store: store),
            environment: EnvironmentProvider.preview()) { _ in }
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        pump()
        #expect(window.appearance?.name == .darkAqua)
        let point = NSPoint(x: 90, y: 40)
        for count in 1...2 {
            try send(window, .leftMouseDown, point, clicks: count)
            try send(window, .leftMouseUp, point, clicks: count)
        }
        #expect(store.selectedDay == "2026-08-31")
        let back = NSPoint(x: 57, y: size.height - 24)
        try send(window, .leftMouseDown, back)
        try send(window, .leftMouseUp, back)
        #expect(wait { store.selectedDay == nil })
    }

    @Test func draggingASpanStartsANewLineInTheDayPlan() throws {
        _ = NSApplication.shared
        let day = "2026-10-26"
        let size = NSSize(width: 300, height: 740)
        let store = DataStore(previewData: CalendarData())
        struct Host: View {
            @ObservedObject var store: DataStore
            let focus = FocusSession()
            let rain = AmbientPlayer()
            let day: String
            var body: some View {
                DayTimeRailView(dayKey: day, sunrise: nil, sunset: nil)
                    .environmentObject(store)
                    .environmentObject(focus)
                    .environmentObject(rain)
                    .frame(width: 300, height: 740)
            }
        }
        let window = CalendarWindow(contentRect: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: size),
                                    styleMask: [.borderless], backing: .buffered, defer: false)
        window.store = store
        window.contentView = FirstMouseHostingView(rootView: Host(store: store, day: day))
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        pump()

        let point = { (minute: Int) in NSPoint(x: 110, y: size.height - 10 - CGFloat(minute)) }
        try send(window, .leftMouseDown, point(480))
        for step in 1...3 { try send(window, .leftMouseDragged, point(480 + 30 * step)) }
        try send(window, .leftMouseUp, point(570))
        #expect(wait { !store.data.tasks(on: day).isEmpty })

        let created = try #require(store.data.tasks(on: day).first)
        #expect(store.isEditing(.day(day), field: .title(created.id)))
        #expect(store.editText == "")
        #expect(store.data.tasks(on: day).map(\.text) == ["09:00-10:30"])
    }
}
