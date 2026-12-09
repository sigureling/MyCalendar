import SwiftUI

struct PageSlide: ViewModifier {
    let store: DataStore
    let side: CGFloat

    static let animation = Animation.spring(response: 0.32, dampingFraction: 0.86)

    func body(content: Content) -> some View {
        content
            .scaleEffect(side == 0 ? 1 : 0.985)
            .visualEffect { [store, side] view, geo in
                view.offset(x: side * CGFloat(MainActor.assumeIsolated { store.slideDirection }) * geo.size.width * 0.18)
            }
            .opacity(side == 0 ? 1 : 0)
    }
}

extension AnyTransition {
    @MainActor static func pageSlide(_ store: DataStore) -> AnyTransition {
        .asymmetric(insertion: .modifier(active: PageSlide(store: store, side: 1), identity: PageSlide(store: store, side: 0)),
                    removal: .modifier(active: PageSlide(store: store, side: -1), identity: PageSlide(store: store, side: 0)))
    }
}
