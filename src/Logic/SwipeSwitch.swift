import CoreGraphics

struct GesturePhase: OptionSet, Sendable {
    let rawValue: UInt

    static let began = GesturePhase(rawValue: 1 << 0)
    static let changed = GesturePhase(rawValue: 1 << 2)
    static let ended = GesturePhase(rawValue: 1 << 3)
    static let cancelled = GesturePhase(rawValue: 1 << 4)
    static let mayBegin = GesturePhase(rawValue: 1 << 5)
    static let known: GesturePhase = [.began, .changed, .ended, .cancelled, .mayBegin]
}

struct SwipeSwitch {
    enum Action: Equatable {
        case none, prevMonth, nextMonth
    }

    let threshold: CGFloat = 45

    private var armed = true
    private var acc: CGFloat = 0

    mutating func handle(dx: CGFloat, dy: CGFloat, phase: GesturePhase, momentumPhase: GesturePhase) -> Action {
        guard momentumPhase.isEmpty else { return .none }
        if !phase.isDisjoint(with: [.began, .mayBegin, .ended, .cancelled]) {
            armed = true
            acc = 0
            return .none
        }
        guard abs(dx) > abs(dy) else { return .none }
        if phase.isEmpty { return drag(dx: dx, dy: dy) }
        guard armed else { return .none }
        acc += dx
        if acc <= -threshold { armed = false; return .nextMonth }
        if acc >= threshold { armed = false; return .prevMonth }
        return .none
    }

    func drag(dx: CGFloat, dy: CGFloat) -> Action {
        guard abs(dx) > abs(dy), abs(dx) >= threshold else { return .none }
        return dx < 0 ? .nextMonth : .prevMonth
    }
}
