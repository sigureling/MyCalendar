import SwiftUI

struct TripSummary: View {
    let trip: Trip
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var mismatchHovered = false

    var body: some View {
        if let stats = store.stats(for: trip.id), stats.stopCount > 0 {
            VStack(alignment: .leading, spacing: 8) {
                NightsBar(trip: trip, places: store.itinerary(in: trip.id).map(\.place), stats: stats,
                          selectedStopID: model.sidebar == .trip(trip.id) ? model.selectedStopID : nil) { stopID in
                    model.reveal(.stop(stopID), inTrip: trip.id)
                }
                chips(stats)
                warnings(stats)
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.7)))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        }
    }

    private func chips(_ s: TripStats) -> some View {
        HStack(spacing: 10) {
            stat("mappin.circle", "\(s.stopCount) 站")
            stat("moon.stars", "\(trip.displayedNights) 晚")
            if s.totalKm > 0 { stat("ruler", Geo.formatKm(s.totalKm)).help("相邻两站直线距离之和") }
            if !s.countries.isEmpty {
                Text(s.countries.compactMap(Geo.flag).joined(separator: " "))
                    .help(s.countries.map { PlaceGrouping.countryName($0) }.joined(separator: "、"))
            }
            Spacer(minLength: 0)
            if trip.displayedNights > 0 {
                stat("bed.double", "\(s.lodgedNights)/\(trip.displayedNights)")
                    .foregroundStyle(s.lodgedNights == trip.displayedNights ? Color.green : Color.secondary).help("已填写住宿的晚数")
            }
        }
        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
    }

    @ViewBuilder
    private func warnings(_ s: TripStats) -> some View {
        let unplanned = s.unplannedNights ?? 0
        let modes = s.usedModes
        if unplanned != 0 || s.undecidedSegments > 0 || !modes.isEmpty {
            HStack(spacing: 6) {
                ForEach(modes) { mode in
                    Label("\(s.modeCounts[mode] ?? 0)", systemImage: mode.symbolName).foregroundStyle(mode.tint)
                        .help("\(mode.title) \(s.modeCounts[mode] ?? 0) 段")
                }
                if s.undecidedSegments > 0 {
                    Label("\(s.undecidedSegments) 段未定", systemImage: "questionmark.circle").foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if unplanned != 0 {
                    let tint = unplanned > 0 ? Color.orange : Color.red
                    Button {
                        store.fitEndDateToPlan(trip.id)
                    } label: {
                        Label(unplanned > 0 ? "\(unplanned) 晚未安排" : "超出 \(-unplanned) 晚",
                              systemImage: "exclamationmark.triangle.fill")
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(tint.opacity(mismatchHovered ? 0.20 : 0.10)))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(tint)
                    .onHover { mismatchHovered = $0 }
                    .animation(.easeOut(duration: 0.12), value: mismatchHovered)
                    .help("调整结束日期以匹配已安排晚数")
                }
            }
            .font(.caption).labelStyle(CompactLabelStyle())
        }
    }

    private func stat(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).labelStyle(CompactLabelStyle()).monospacedDigit()
    }
}

struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon; configuration.title }
    }
}

struct NightsBar: View {
    let trip: Trip
    let places: [Place]
    let stats: TripStats
    var selectedStopID: UUID? = nil
    var onSelect: (UUID) -> Void

    var body: some View {
        let total = max(trip.displayedNights, 1)
        let unplanned = max(0, stats.unplannedNights ?? 0)
        let spacing: CGFloat = 1.5
        let passWidth: CGFloat = 3.5
        let barCount = trip.stops.count + (unplanned > 0 ? 1 : 0)
        let zeroCount = trip.stops.filter { $0.nights == 0 }.count
        GeometryReader { geo in
            let gaps = CGFloat(max(0, barCount - 1)) * spacing
            let available = max(0, geo.size.width - CGFloat(zeroCount) * passWidth - gaps)
            let unit = available / CGFloat(total)
            HStack(spacing: spacing) {
                ForEach(Array(trip.stops.enumerated()), id: \.element.id) { index, stop in
                    let name = places.indices.contains(index) ? places[index].name : ""
                    let active = selectedStopID == stop.id
                    let dimmed = selectedStopID != nil && !active
                    let barWidth = stop.nights == 0 ? passWidth : max(unit * CGFloat(stop.nights), passWidth)
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(Color.stop(index))
                        .opacity(dimmed ? 0.52 : 1)
                        .frame(width: barWidth, height: active ? 18 : 15)
                        .overlay {
                            if active {
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .strokeBorder(.white.opacity(0.9), lineWidth: 1.4)
                            }
                        }
                        .overlay {
                            if barWidth > 34 {
                                Text(stop.nights > 0 ? "\(index + 1) · \(stop.nights)" : "")
                                    .font(.system(size: 9, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                            }
                        }
                        .help("\(index + 1). \(name) · \(stop.nights == 0 ? "当天离开" : "\(stop.nights) 晚")")
                        .onTapGesture { onSelect(stop.id) }
                }
                if unplanned > 0 {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous).fill(Color.secondary.opacity(0.16))
                        .overlay(RoundedRectangle(cornerRadius: 3.5, style: .continuous).strokeBorder(.secondary.opacity(0.4),
                                                                                style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                        .frame(width: max(unit * CGFloat(unplanned), passWidth), height: 15).help("\(unplanned) 晚未安排")
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: trip.stops.map(\.nights))
            .animation(.easeOut(duration: 0.16), value: selectedStopID)
        }
        .frame(height: 18)
    }
}
