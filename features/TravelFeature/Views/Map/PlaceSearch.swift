import SwiftUI
import MapKit
import FeatureKit

@MainActor
@Observable
final class PlaceSearchModel: NSObject, MKLocalSearchCompleterDelegate {
    var query = "" {
        didSet {
            guard query != oldValue else { return }
            errorMessage = nil
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                completions = []
                completer.cancel()
            } else {
                if let region = biasRegion?() { completer.region = region }
                completer.queryFragment = query
            }
        }
    }
    var completions: [MKLocalSearchCompletion] = []
    var isResolving = false
    var errorMessage: String?
    @ObservationIgnored var biasRegion: (() -> MKCoordinateRegion?)?

    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = Array(completer.results.prefix(8))
        Task { @MainActor [weak self] in
            self?.completions = results
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.completions = []
        }
    }

    func resolve(_ completion: MKLocalSearchCompletion) async -> SearchResult? {
        await run(MKLocalSearch.Request(completion: completion), fallbackName: completion.title)
    }

    func resolveQuery() async -> SearchResult? {
        if let first = completions.first { return await resolve(first) }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let region = biasRegion?() { request.region = region }
        return await run(request, fallbackName: query)
    }

    private func run(_ request: MKLocalSearch.Request, fallbackName: String) async -> SearchResult? {
        isResolving = true
        defer { isResolving = false }
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first else {
                errorMessage = "没有找到“\(fallbackName)”"
                return nil
            }
            errorMessage = nil
            let name = item.name ?? fallbackName
            let placemark = item.placemark
            var address = placemark.title
            if address == name { address = nil }
            let country = PlaceGrouping.normalizedCountry(placemark.isoCountryCode)
            return SearchResult(name: name, address: address, coordinate: placemark.coordinate, countryCode: country,
                                region: PlaceGrouping.normalizedUKRegion(placemark.administrativeArea, countryCode: country))
        } catch {
            errorMessage = "搜索失败，请检查网络连接"
            return nil
        }
    }
}

struct MapSearchOverlay: View {
    @Environment(AppModel.self) private var model
    @Environment(TravelStore.self) private var store
    @State private var search = PlaceSearchModel()
    @State private var highlightedIndex = 0
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.primary)
                TextField("搜索地点（⌘F）", text: $search.query).textFieldStyle(.plain).focused($focused)
                    .onSubmit { Task { await pickHighlightedOrQuery() } }
                    .onExitCommand { clear() }
                    .onKeyPress(.downArrow) { moveHighlight(1) }
                    .onKeyPress(.upArrow) { moveHighlight(-1) }
                if search.isResolving {
                    ProgressView().controlSize(.small)
                } else if !search.query.isEmpty || model.searchResult != nil {
                    Button { clear() } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain).help("清除")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)

            if let message = search.errorMessage {
                Divider()
                Text(message).font(.system(size: AppTypography.body)).foregroundStyle(.primary).padding(10)
            } else if model.searchResult == nil, focused, !search.completions.isEmpty {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(search.completions.enumerated()), id: \.offset) { index, completion in
                            let active = highlightedIndex == index
                            Button {
                                Task { await pick(completion) }
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(completion.title).font(.system(size: AppTypography.body)).lineLimit(1)
                                    if !completion.subtitle.isEmpty {
                                        Text(completion.subtitle).font(.system(size: AppTypography.caption)).foregroundStyle(.primary).lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 6)
                                .contentShape(Rectangle())
                                .background(active ? Color.accentColor.opacity(0.14) : .clear)
                            }
                            .buttonStyle(.plain).onHover { if $0 { highlightedIndex = index } }
                        }
                    }
                }
                .frame(maxHeight: 320).fixedSize(horizontal: false, vertical: true)
            }

            if let result = model.searchResult {
                Divider()
                resultCard(result)
            }
        }
        .font(.system(size: AppTypography.body))
        .frame(width: 330).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.primary.opacity(0.1)))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2).onAppear { search.biasRegion = { [model] in model.visibleRegion } }
        .onChange(of: model.searchFocusToken) { focused = true }
        .onChange(of: search.query) { model.searchResult = nil; highlightedIndex = 0 }
    }

    private func resultCard(_ result: SearchResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(result.name).font(.system(size: AppTypography.body, weight: .medium))
            if let address = result.address {
                Text(address).font(.system(size: AppTypography.caption)).foregroundStyle(.primary).lineLimit(2)
            }
            HStack {
                if model.isDrawingRoute {
                    Button { add(toTrip: false) } label: { Label("加入连线", systemImage: "plus") }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                } else if let tripID = model.currentTripID, let trip = store.trip(tripID) {
                    Button { add(toTrip: true) } label: { Label("加入“\(trip.name)”", systemImage: "plus").lineLimit(1) }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    Button { add(toTrip: false) } label: { Label("仅保存为地点", systemImage: "mappin") }.buttonStyle(.bordered)
                } else {
                    Button { add(toTrip: false) } label: { Label("加入地点", systemImage: "mappin") }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                }
            }
            .controlSize(.regular)
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func moveHighlight(_ delta: Int) -> KeyPress.Result {
        guard !search.completions.isEmpty else { return .ignored }
        highlightedIndex = min(max(0, highlightedIndex + delta), search.completions.count - 1)
        return .handled
    }

    private func pick(_ completion: MKLocalSearchCompletion) async { show(await search.resolve(completion)) }

    private func pickHighlightedOrQuery() async {
        guard !search.query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if search.completions.indices.contains(highlightedIndex) {
            show(await search.resolve(search.completions[highlightedIndex]))
        } else {
            show(await search.resolveQuery())
        }
    }

    private func show(_ result: SearchResult?) {
        guard let result else { return }
        model.searchResult = result
        model.setCamera(.region(MKCoordinateRegion(center: result.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.8, longitudeDelta: 1.2))))
    }

    private func add(toTrip: Bool) {
        model.addSearchResult(toCurrentTrip: toTrip)
        search.query = ""
        focused = toTrip || model.isDrawingRoute
    }

    private func clear() {
        search.query = ""
        search.errorMessage = nil
        model.searchResult = nil
        focused = false
    }
}
