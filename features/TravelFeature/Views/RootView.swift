import SwiftUI
import FeatureKit

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var countryLookup = CountryLookup()

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            SidebarView().navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 520)
        } detail: {
            TravelMapView()
        }
        .overlay {
            if let reading = model.reading {
                PDFReaderView(reading: reading, style: ReaderStyle(ink: .primary, accent: .accentColor, paper: .windowBackgroundColor,
                                                                   wall: Color(nsColor: .windowBackgroundColor), isDark: scheme == .dark), back: "旅行")
                    .id(ObjectIdentifier(reading))
            }
        }
        .toolbar(model.reading == nil ? .automatic : .hidden, for: .windowToolbar)
        .background { shortcuts }
        .navigationTitle(windowTitle).navigationSubtitle(windowSubtitle)
        .confirmationDialog(deletionTitle, isPresented: deletionBinding, titleVisibility: .visible) {
            Button(deletionActionTitle, role: .destructive) { model.confirmDelete() }
            Button("取消", role: .cancel) { model.pendingDeletion = nil }
        } message: {
            Text(deletionMessage)
        }
        .onChange(of: store.places.map(\.id), initial: true) {
            countryLookup.fillMissing(in: store)
        }
        .alert("提示", isPresented: alertBinding) {
            Button("好") { model.alertMessage = nil; store.lastError = nil }
        } message: {
            Text(model.alertMessage ?? store.lastError ?? "")
        }
    }

    private var shortcuts: some View {
        Group {
            Button("新建旅行") { model.newTrip() }
                .keyboardShortcut("n")
            Button("搜索地点") { model.focusSearch() }
                .keyboardShortcut("f")
            Button("导出 PDF") { model.exportCurrentTrip() }
                .keyboardShortcut("e", modifiers: [.command, .shift]).disabled(model.currentTripID == nil || model.isExporting)
            Button("删除所选项目") { model.requestDeleteSelection() }
                .keyboardShortcut(.delete, modifiers: .command).disabled(!model.canDeleteSelection)
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }

    private var windowSubtitle: String {
        if let id = model.currentTripID, let trip = store.trip(id) {
            return Fmt.tripRange(start: trip.startDate, end: trip.endDate)
        }
        if model.sidebar == .places { return model.placeScope?.title ?? "地点层级" }
        return ""
    }

    private var windowTitle: String {
        if let id = model.currentTripID, let trip = store.trip(id) { return trip.name }
        if model.sidebar == .places { return "所有地点" }
        return "旅行"
    }

    private var deletionTitle: String {
        switch model.pendingDeletion {
        case .trip(let id): "删除旅行“\(store.trip(id)?.name ?? "")”？"
        case .place(let id): "删除地点“\(store.place(id)?.name ?? "")”？"
        case nil: "删除？"
        }
    }

    private var deletionActionTitle: String {
        switch model.pendingDeletion {
        case .place: "删除地点"
        case .trip, nil: "删除旅行"
        }
    }

    private var deletionMessage: String {
        switch model.pendingDeletion {
        case .trip, nil:
            return "旅行中的安排和路线段会被删除，地点本身仍保留在地点层级。此操作无法撤销。"
        case .place(let id):
            let trips = store.tripsByPlace[id] ?? []
            if trips.isEmpty {
                return "该地点将被永久删除。此操作无法撤销。"
            }
            let names = trips.map(\.name).joined(separator: "、")
            return "该地点已被 \(trips.count) 次旅行（\(names)）使用，删除后对应站点与路线段也会一并移除。此操作无法撤销。"
        }
    }

    private var deletionBinding: Binding<Bool> {
        Binding(get: { model.pendingDeletion != nil }, set: { if !$0 { model.pendingDeletion = nil } })
    }

    private var alertBinding: Binding<Bool> {
        Binding(get: { model.alertMessage != nil || store.lastError != nil },
                set: { if !$0 { model.alertMessage = nil; store.lastError = nil } })
    }
}
