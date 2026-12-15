import SwiftUI

struct PageSlide: Transition {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let direction: Int

    static let animation = Animation.easeOut(duration: 0.22)

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .offset(x: !reduceMotion && phase == .willAppear ? CGFloat(direction) * 24 : 0)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}
