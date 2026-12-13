import Combine
import FeatureKit
import Foundation

@MainActor
final class FocusSession: ObservableObject {
    enum Stage: Equatable {
        case idle
        case running(end: Date, total: TimeInterval)
        case paused(remaining: TimeInterval, total: TimeInterval)
    }

    @Published private(set) var phase: Stage = .idle
    @Published private(set) var durationMinutes: Int = FocusTimer.defaultMinutes
    @Published private(set) var boundTask: FocusTimer.ActiveTask?

    private let timer = OneShotTimer()
    private weak var rain: AmbientPlayer?
    private var boundMinutes: Int?

    init(rain: AmbientPlayer? = nil) {
        self.rain = rain
    }

    var isRunning: Bool {
        if case .running = phase { true } else { false }
    }

    var canReset: Bool {
        phase != .idle || durationMinutes != idleMinutes || boundTask != nil
    }

    private var idleMinutes: Int { boundMinutes ?? FocusTimer.defaultMinutes }

    private func countdown(at now: Date) -> (remaining: TimeInterval, total: TimeInterval) {
        switch phase {
        case .idle: (TimeInterval(durationMinutes * 60), TimeInterval(durationMinutes * 60))
        case .running(let end, let total): (end.timeIntervalSince(now), total)
        case .paused(let remaining, let total): (remaining, total)
        }
    }

    func remainingSeconds(at now: Date) -> Int {
        max(0, Int(ceil(countdown(at: now).remaining)))
    }

    func progress(at now: Date) -> Double {
        guard phase != .idle else { return 0 }
        let (remaining, total) = countdown(at: now)
        guard total > 0 else { return 0 }
        return min(1, max(0, 1 - max(0, remaining) / total))
    }

    func adjust(by delta: Int) {
        guard phase == .idle else { return }
        durationMinutes = max(1, min(180, durationMinutes + delta))
    }

    func prepare(_ task: FocusTimer.ActiveTask, now: Date = Dates.now()) {
        guard phase == .idle else { return }
        let minutes = FocusTimer.remainingMinutes(for: task, now: now)
        boundTask = task
        boundMinutes = minutes
        durationMinutes = minutes
    }

    func toggle() {
        if isRunning { pause() } else { start() }
    }

    func start(now: Date = Dates.now()) {
        let total: TimeInterval
        let remaining: TimeInterval
        switch phase {
        case .running:
            return
        case .paused(let rem, let tot):
            total = tot
            remaining = max(1, rem)
        case .idle:
            total = TimeInterval(durationMinutes * 60)
            remaining = total
        }
        let end = now.addingTimeInterval(remaining)
        phase = .running(end: end, total: total)
        rain?.play()
        timer.schedule(at: end) { [weak self] in self?.complete() }
    }

    func pause(now: Date = Dates.now()) {
        guard case .running(let end, let total) = phase else { return }
        timer.cancel()
        phase = .paused(remaining: max(1, end.timeIntervalSince(now)), total: total)
        rain?.stop()
    }

    func reset() {
        if phase == .idle && durationMinutes == idleMinutes {
            boundTask = nil
            boundMinutes = nil
        }
        complete()
    }

    func syncTask(in tasks: [TaskItem], dayKey: String) {
        guard let bound = boundTask, bound.dayKey == dayKey else { return }
        guard let task = tasks.first(where: { $0.id == bound.id }) else {
            boundTask = nil
            boundMinutes = nil
            return
        }
        let next = FocusTimer.activeTask(from: task, dayKey: dayKey, defaultStart: bound.start)
        if boundTask != next { boundTask = next }
    }

    func complete() {
        timer.cancel()
        rain?.stop()
        phase = .idle
        durationMinutes = idleMinutes
    }
}
