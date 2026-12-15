import SwiftUI

struct DockItem: Identifiable {
    let id: String
    let title: String
    let icon: AnyView
    let open: @MainActor () -> Void
}

struct IntegrationDock: View {
    let items: [DockItem]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { DockItemView(item: $0) }
        }
        .padding(4).tileStyle()
    }
}

private struct DockItemView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: DockItem
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 5) {
            item.icon.frame(width: 26, height: 22)
                .offset(y: hovering && !reduceMotion ? -2 : 0)
            Text(item.title).font(.system(size: Theme.planTextSize, weight: .medium, design: theme.bodyDesign))
                .foregroundStyle(hovering ? theme.accent : theme.text).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 9)
        .background(hovering ? theme.hover : Color.clear,
                    in: RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous))
        .contentShape(Rectangle()).onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
        .onTapGesture(count: 2, perform: item.open).help(item.title).accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton).accessibilityAction { item.open() }
    }
}
