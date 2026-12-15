import SwiftUI
import FeatureKit

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View { list.listStyle(.sidebar) }

    private var list: some View {
        ScrollViewReader { proxy in
            content
                .onChange(of: model.selection) {
                    guard let id = scrollTarget else { return }
                    withAnimation { proxy.scrollTo(id) }
                }
        }
    }

    private var scrollTarget: AnyHashable? {
        switch model.selection {
        case .place(let id): id
        case .stop(let id): dayRow(of: id)
        case .segment(let key): dayRow(of: key.toStopID)
        case nil: nil
        }
    }

    private func dayRow(of stopID: UUID) -> AnyHashable? {
        guard let trip = model.currentTripID.flatMap(store.trip),
              let index = trip.stops.firstIndex(where: { $0.id == stopID }) else { return nil }
        return DayRowID(tripID: trip.id, day: trip.timeline[index].startDay)
    }

    private var content: some View {
        List {
            PlacesSection()
            DisclosureRow(isExpanded: model.tripsExpanded, isSelected: false, toggle: { model.tripsExpanded.toggle() },
                          select: { model.tripsExpanded.toggle() }) {
                Label("旅行", systemImage: "suitcase")
                Spacer()
                Text("\(store.trips.count)").foregroundStyle(.primary).monospacedDigit()
                RowButton(symbol: "plus", help: "新建旅行（⌘N）", action: model.newTrip)
            }
            if model.tripsExpanded {
                ForEach(store.tripsByDate) { trip in
                    TripSection(trip: trip).padding(.leading, 16)
                }
            }
        }
        .onDeleteCommand { model.requestDeleteSelection() }
        .onExitCommand { model.collapseSelection() }
    }
}

struct RowButton: View {
    var symbol: String
    var help: String
    var action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.callout.weight(.medium))
                .foregroundStyle(.primary)
                .frame(width: 20, height: 20)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(hovered ? 0.10 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .help(help)
    }
}

struct DisclosureRow<Content: View>: View {
    var isExpanded: Bool
    var isSelected: Bool
    var toggle: () -> Void
    var select: () -> Void
    @ViewBuilder var content: Content
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 4) {
            Button(action: { withAnimation(.easeInOut(duration: 0.2)) { toggle() } }) {
                Image(systemName: "chevron.right").font(.system(size: AppTypography.caption, weight: .medium)).foregroundStyle(.primary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0)).frame(width: 16, height: 22).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(isExpanded ? "折叠" : "展开")
            content
        }
        .font(.system(size: AppTypography.body))
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 3).padding(.horizontal, 4)
        .rowFill(selected: isSelected, hovered: hovered)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .onTapGesture(perform: select)
    }
}

extension View {
    func rowFill(selected: Bool, hovered: Bool, radius: CGFloat = 6, hoverOpacity: Double = 0.05) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(selected ? Color.accentColor.opacity(0.18) : (hovered ? Color.primary.opacity(hoverOpacity) : .clear)))
    }
}
