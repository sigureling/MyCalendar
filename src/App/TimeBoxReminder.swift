import FeatureKit
import AppKit
import Combine
import Foundation

@MainActor
final class TimeBoxReminder: ObservableObject {
    @Published private(set) var active: TimeBox?

    private let store: DataStore
    private let isCalendarVisible: () -> Bool
    private let timer = OneShotTimer()
    private var scheduled: Scheduled?
    private var cancellables: Set<AnyCancellable> = []

    private struct Scheduled: Equatable {
        let id: UUID
        let start: Date
    }

    init(store: DataStore, isCalendarVisible: @escaping () -> Bool = { true }) {
        self.store = store
        self.isCalendarVisible = isCalendarVisible
        store.$data.combineLatest(store.$today, store.$editing).dropFirst().sink { [weak self] data, today, editing in
                let key = Dates.key(today)
                if editing?.dayKey == key {
                    self?.stopTimer()
                } else {
                    self?.reschedule(boxes: TimeBox.today(in: data, dayKey: key), now: Dates.now())
                }
            }
            .store(in: &cancellables)
        reschedule(boxes: TimeBox.today(in: store.data, dayKey: store.todayKey), now: Dates.now())
    }

    func clearBadge() { NSApp?.dockTile.badgeLabel = nil }

    func dismiss() {
        if active != nil { DebugLog.log("时间箱提醒已关闭") }
        clearActive()
    }

    func refresh() {
        let now = Dates.now()
        let boxes = TimeBox.today(in: store.data, dayKey: store.todayKey)
        if !store.isEditingToday, let due = TimeBox.due(at: now, in: boxes) { present(due) }
        reschedule(boxes: boxes, now: now)
    }

    private func reschedule(boxes: [TimeBox], now: Date) {
        if let active, !boxes.contains(where: { $0.id == active.id && !$0.isDone && $0.start == active.start }) {
            clearActive()
        }
        guard let next = TimeBox.next(after: now, in: boxes) else { return stopTimer() }
        let key = Scheduled(id: next.id, start: next.start)
        if scheduled == key, timer.isArmed { return }
        scheduled = key
        timer.schedule(at: next.start) { [weak self] in self?.fire() }
    }

    private func stopTimer() {
        timer.cancel()
        scheduled = nil
    }

    private func fire() {
        stopTimer()
        refresh()
    }

    private func present(_ box: TimeBox) {
        guard active?.id != box.id || active?.start != box.start else { return }
        active = box
        DebugLog.log("时间箱提醒：\(box.text)")
        if let app = NSApp, !app.isActive || !isCalendarVisible() {
            app.dockTile.badgeLabel = "1"
            app.requestUserAttention(.informationalRequest)
        }
    }

    private func clearActive() {
        active = nil
        clearBadge()
    }
}
