import CoreGraphics

struct PlanLayout: Equatable, Sendable {
    let habit: CGFloat
    let backlog: CGFloat

    static func sideWidth(gridWidth: CGFloat, gap: CGFloat) -> CGFloat {
        let cell = (gridWidth - GridLayout.spacing * 6) / 7
        return max(0, cell * 2 + GridLayout.spacing * 1.5 - gap / 2)
    }

    init(width: CGFloat, spacing: CGFloat) {
        let available = max(0, width - spacing)
        backlog = min(available, Self.sideWidth(gridWidth: width, gap: spacing))
        habit = available - backlog
    }
}
