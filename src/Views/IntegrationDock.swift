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
        HStack(spacing: Theme.sectionSpacing) {
            ForEach(items) { DockCard(item: $0).frame(maxWidth: .infinity) }
        }
    }
}

private struct DockCard: View {
    @Environment(\.theme) private var theme
    let item: DockItem
    @State private var hovering = false

    var body: some View {
        let iconRadius: CGFloat = theme.tileRadius == 0 ? 0 : theme.tileRadius + 1
        VStack(spacing: 7) {
            item.icon.frame(width: 26, height: 20).offset(y: 0.5).frame(width: 34, height: 34)
                .background(theme.cozyWall, in: RoundedRectangle(cornerRadius: iconRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: iconRadius, style: .continuous).stroke(theme.dockRing, lineWidth: 1))
                .shadow(color: theme.cozyShadow, radius: theme.shadowRadius == 0 ? 0 : 1.5,
                        x: theme.shadowOffset.width, y: theme.shadowOffset.height)
                .offset(y: hovering ? -2 : 0)
                .scaleEffect(hovering ? 1.04 : 1)
            Text(item.title).font(.system(size: Theme.planTextSize, weight: .medium, design: theme.bodyDesign))
                .foregroundStyle(theme.text).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(hovering ? theme.hover : Color.clear,
                    in: RoundedRectangle(cornerRadius: theme.tileRadius, style: .continuous)).tileStyle()
        .contentShape(Rectangle()).onHover { hovering = $0 }
        .animation(.spring(response: 0.24, dampingFraction: 0.72), value: hovering)
        .onTapGesture(count: 2, perform: item.open).help(item.title).accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton).accessibilityAction { item.open() }
    }
}
