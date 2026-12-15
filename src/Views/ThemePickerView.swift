import SwiftUI

struct ThemePickerView: View {
    @Environment(\.theme) private var theme
    @ObservedObject var store: DataStore

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
            ForEach(VisualStyle.allCases) { style in
                StyleCard(preview: Theme.style(style), selected: style == (store.data.settings.style ?? .standard)) {
                    store.setStyle(style)
                }
            }
        }
        .padding(12).frame(width: 300).background(theme.card)
    }
}

private struct StyleCard: View {
    let preview: Theme
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: preview.tileRadius, style: .continuous)
        Button(action: action) {
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(14...16, id: \.self) { day in
                        VStack(spacing: 4) {
                            Text("\(day)").font(.system(size: Theme.emphasisSize, weight: .medium, design: Theme.monoDesign))
                                .foregroundStyle(day == 14 ? preview.onAccent : day == 16 ? preview.weekend : preview.text)
                                .frame(width: 21, height: 18)
                                .background(day == 14 ? preview.accent : Color.clear, in: shape)
                            Rectangle().fill(day == 15 ? preview.done : preview.faint).frame(width: 13, height: 2)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 5)
                        .background(day == 14 ? preview.todayFill : Color.clear, in: shape)
                        .background(preview.tile, in: shape)
                    }
                }
                HStack {
                    Text(preview.style.title).font(.system(size: Theme.bodySize, weight: .medium, design: preview.titleDesign))
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(preview.accent)
                    }
                }
            }
            .padding(9).foregroundStyle(preview.text)
            .background(preview.card, in: shape)
            .overlay(shape.strokeBorder(selected || hovered ? preview.accent : preview.tileBorder, lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain).onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .accessibilityLabel(preview.style.title).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
