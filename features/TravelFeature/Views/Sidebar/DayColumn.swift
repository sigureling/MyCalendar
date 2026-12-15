import SwiftUI
import FeatureKit

struct DayBlock<Content: View>: View {
    let trip: Trip
    let day: Int
    var isDeparture = false
    var color: Color
    var sameStopPrevLodging: String? = nil
    @ViewBuilder var content: Content
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var targeted = false
    @State private var hovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Capsule()
                .fill(color.opacity(isDeparture ? 0.25 : 0.72))
                .frame(width: 3)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(Fmt.compactDay(day, in: trip)).font(.system(size: AppTypography.body, weight: .medium)).monospacedDigit()
                    if overflow { Text("超出").font(.system(size: AppTypography.caption)).foregroundStyle(.red).help("超出结束日期") }
                    Spacer(minLength: 0)
                    if let prev = sameStopPrevLodging, hovered {
                        Button("同上") {
                            store.setLodging(prev, night: day, in: trip.id)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: AppTypography.caption, weight: .medium))
                        .foregroundStyle(color)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(color.opacity(0.14), in: Capsule())
                        .help("沿用前一晚住宿：\(prev)")
                        .transition(.opacity)
                    }
                    if !isDeparture { bedIcon }
                }
                if isDeparture {
                    Text("离开").font(.system(size: AppTypography.caption)).foregroundStyle(.primary)
                } else {
                    ExpandableNote(text: lodging, editLines: 1...30, help: "当晚住宿")
                        .font(.system(size: AppTypography.caption))
                }
            }
            .frame(width: 108, alignment: .topLeading).frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true).padding(8)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(color.opacity(targeted ? 0.22 : (hovered ? 0.11 : 0.075))))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(targeted ? Color.accentColor : color.opacity(hovered ? 0.22 : 0.08), lineWidth: targeted ? 2 : 0.8))
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
        .animation(.easeOut(duration: 0.14), value: targeted)
        .dropDestination(for: String.self) { items, _ in items.first.map { model.drop($0, onDay: day, in: trip.id) } ?? false }
            isTargeted: { targeted = $0 }
    }

    private var bedIcon: some View {
        let has = trip.lodging[day] != nil
        return Image(systemName: has ? "bed.double.fill" : "bed.double").font(.system(size: AppTypography.caption))
            .foregroundStyle(has ? AnyShapeStyle(color) : AnyShapeStyle(.primary)).help("当晚住宿")
    }

    private var lodging: Binding<String> {
        Binding(get: { store.trip(trip.id)?.lodging[day] ?? "" }, set: { store.setLodging($0, night: day, in: trip.id) })
    }

    private var overflow: Bool { trip.spanNights.map { day > $0 || (day == $0 && !isDeparture) } ?? false }
}
