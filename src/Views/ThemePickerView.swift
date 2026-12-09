import SwiftUI

struct ThemePickerView: View {
    @Environment(\.theme) private var theme
    @ObservedObject var store: DataStore

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), ]

    var body: some View {
        let current = store.data.settings.style ?? .standard
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("视觉风格").font(.system(size: Theme.dayTextSize, weight: .semibold, design: theme.titleDesign))
                    .foregroundStyle(theme.text)
                Spacer()
                Text(current.title).font(.system(size: Theme.daySmallSize, weight: .medium, design: Theme.monoDesign))
                    .foregroundStyle(theme.accent)
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(VisualStyle.allCases) { candidate in
                    StyleCard(candidate: candidate, selected: candidate == current) {
                        store.setStyle(candidate)
                    }
                }
            }
        }
        .padding(14).frame(width: 316).background(theme.popoverBackground)
    }
}

private struct StyleCard: View {
    @Environment(\.theme) private var activeTheme
    let candidate: VisualStyle
    let selected: Bool
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        let preview = Theme.style(candidate)
        let cardShape = RoundedRectangle(cornerRadius: preview.tileRadius == 0 ? 0 : max(4, preview.tileRadius), style: .continuous)
        let outerShape = RoundedRectangle(cornerRadius: activeTheme.tileRadius == 0 ? 0 : 9, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                previewThumb(preview, shape: cardShape)
                HStack(spacing: 4) {
                    Text(candidate.title).font(.system(size: Theme.planTextSize, weight: .semibold, design: preview.titleDesign))
                        .foregroundStyle(activeTheme.text)
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(activeTheme.accent)
                    }
                }
                Text(candidate.subtitle).font(.system(size: Theme.smallSize, design: activeTheme.bodyDesign))
                    .foregroundStyle(activeTheme.secondaryText).lineLimit(1)
            }
            .padding(8).background(outerShape.fill(selected ? activeTheme.todayFill : (hovered ? activeTheme.hover : Color.clear))
            ).overlay(
                outerShape.strokeBorder(selected ? activeTheme.accent : activeTheme.divider, lineWidth: selected ? 1.5 : 0.75)
            ).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovered = $0 }
    }

    private func previewThumb(_ preview: Theme, shape: RoundedRectangle) -> some View {
        let barRadius: CGFloat = preview.tileRadius == 0 ? 0 : 1.25
        return ZStack {
            shape.fill(preview.card)
            HStack(spacing: 4) {
                sampleTile(preview, today: true) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: preview.badgeRadius, style: .continuous)
                                .fill(preview.accent).frame(width: 8, height: 8)
                            Text("Aa").font(.system(size: 9, weight: preview.titleWeight, design: preview.titleDesign))
                                .foregroundStyle(preview.text)
                        }
                        RoundedRectangle(cornerRadius: barRadius, style: .continuous).fill(preview.done).frame(width: 24, height: 2.5)
                        RoundedRectangle(cornerRadius: barRadius, style: .continuous).fill(preview.weekend).frame(width: 16, height: 2.5)
                    }
                }
                sampleTile(preview, today: false) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("12").font(.system(size: 8, weight: .semibold, design: Theme.monoDesign)).foregroundStyle(preview.text)
                        RoundedRectangle(cornerRadius: barRadius, style: .continuous).fill(preview.secondaryText.opacity(0.45)).frame(width: 20, height: 2.5)
                        RoundedRectangle(cornerRadius: barRadius, style: .continuous).fill(preview.timeText.opacity(0.75)).frame(width: 14, height: 2.5)
                    }
                }
            }
            .padding(5)
        }
        .frame(height: 44).overlay(shape.strokeBorder(preview.windowBorder, lineWidth: max(0.75, preview.windowBorderWidth * 0.6)))
    }

    private func sampleTile<Content: View>(_ preview: Theme, today: Bool,
                                           @ViewBuilder _ content: () -> Content) -> some View {
        let tile = RoundedRectangle(cornerRadius: preview.tileRadius == 0 ? 0 : max(1.5, preview.tileRadius * 0.45), style: .continuous)
        return content().padding(5).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(preview.tile, in: tile).background(today ? preview.todayFill : Color.clear, in: tile)
            .overlay(tile.strokeBorder(today ? preview.todayBorder : preview.tileBorder,
                                       lineWidth: max(0.5, preview.borderWidth)))
            .shadow(color: preview.tileShadow, radius: min(preview.shadowRadius, 1.5),
                    x: preview.shadowOffset.width * 0.6, y: preview.shadowOffset.height * 0.6)
    }
}
