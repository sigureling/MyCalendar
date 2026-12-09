import SwiftUI
import MapKit

struct DraftMapOverlay: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    var proxy: MapProxy

    var body: some View {
        let cameraVersion = model.draftCameraVersion
        let draft = model.routeDraft ?? []
        let placesByID = store.placesByID
        let points = draft.compactMap { id in
            placesByID[id].flatMap { proxy.convert($0.coordinate, to: .local) }
        }

        Canvas { context, _ in
            _ = cameraVersion
            if points.count > 1 {
                var path = Path()
                path.addLines(points)
                context.stroke(path, with: .color(.white.opacity(0.9)),
                               style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                context.stroke(path, with: .color(.orange),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [10, 6]))
            }
            for point in points {
                let radius: CGFloat = 16
                let circle = Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                                                    width: radius * 2, height: radius * 2))
                context.stroke(circle, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 6))
                context.stroke(circle, with: .color(.orange), style: StrokeStyle(lineWidth: 3))
            }
        }
        .allowsHitTesting(false)
    }
}

struct RouteDraftPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store

    var body: some View {
        let draft = model.routeDraft ?? []
        let placesByID = store.placesByID
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("连线新建旅行", systemImage: "point.topleft.down.to.point.bottomright.curvepath").font(.headline)
                Spacer()
                if !draft.isEmpty {
                    Text("已连 \(draft.count) 站").font(.caption).foregroundStyle(.secondary)
                }
            }
            if !draft.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(draft.enumerated()), id: \.offset) { index, id in
                            if index > 0 { Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.tertiary) }
                            HStack(spacing: 4) {
                                NumberBadge(number: index + 1, size: 18)
                                Text(placesByID[id]?.name ?? "?").font(.callout).lineLimit(1)
                            }
                        }
                    }
                }
            }
            DraftActions(isEmpty: draft.isEmpty)
        }
        .padding(14).frame(maxWidth: 520).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.1)))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
        .onExitCommand { model.cancelDrawingRoute() }
    }
}

private struct DraftActions: View {
    @Environment(AppModel.self) private var model
    @State private var name = ""
    var isEmpty: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField("旅行名称", text: $name, prompt: Text("新的旅行")).textFieldStyle(.roundedBorder).frame(maxWidth: 220)
                .onSubmit { model.finishDrawingRoute(name: name) }
                .onExitCommand { model.cancelDrawingRoute() }
            Spacer()
            Button("撤销") { model.undoLastDraftStop() }
                .disabled(isEmpty)
            Button("取消") { model.cancelDrawingRoute() }
                .keyboardShortcut(.cancelAction)
            Button("创建旅行") { model.finishDrawingRoute(name: name) }
                .buttonStyle(.borderedProminent).disabled(isEmpty)
        }
    }
}
