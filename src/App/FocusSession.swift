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

    init(rain: AmbientPlayer? = nil) {
        self.rain = rain
    }

    var isRunning: Bool {
        if case .running = phase { true } else { false }
    }

    var canReset: Bool {
        phase != .idle || durationMinutes != restingMinutes || boundTask != nil
    }

    private var restingMinutes: Int {
        guard let task = boundTask else { return FocusTimer.defaultMinutes }
        return max(1, min(180, task.end - task.start))
    }

    func remainingSeconds(at now: Date) -> Int {
        switch phase {
        case .idle: durationMinutes * 60
        case .running(let end, _): max(0, Int(ceil(end.timeIntervalSince(now))))
        case .paused(let remaining, _): max(0, Int(ceil(remaining)))
        }
    }

    func progress(at now: Date) -> Double {
        switch phase {
        case .idle:
            return 0
        case .running(let end, let total):
            guard total > 0 else { return 1 }
            return min(1, max(0, 1 - max(0, end.timeIntervalSince(now)) / total))
        case .paused(let remaining, let total):
            guard total > 0 else { return 0 }
            return min(1, max(0, 1 - remaining / total))
        }
    }

    func adjust(by delta: Int) {
        guard phase == .idle else { return }
        durationMinutes = max(1, min(180, durationMinutes + delta))
    }

    func prepare(_ task: FocusTimer.ActiveTask) {
        guard phase == .idle else { return }
        boundTask = task
        durationMinutes = restingMinutes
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
        if phase == .idle && durationMinutes == restingMinutes { boundTask = nil }
        complete()
    }

    func syncTask(in tasks: [TaskItem], dayKey: String) {
        guard let bound = boundTask, bound.dayKey == dayKey else { return }
        guard let task = tasks.first(where: { $0.id == bound.id }) else {
            boundTask = nil
            return
        }
        let next = FocusTimer.activeTask(from: task, dayKey: dayKey, defaultStart: bound.start)
        if boundTask != next { boundTask = next }
    }

    func complete() {
        timer.cancel()
        rain?.stop()
        phase = .idle
        durationMinutes = restingMinutes
    }
}
