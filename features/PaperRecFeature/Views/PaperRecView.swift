import SwiftUI
import AppKit
import FeatureKit

enum Command {
    case newCollection(parent: String?)
    case rename(String)
    case moveCollection(String)
    case merge(String)
    case trashCollections([String])
    case addItems([String])
    case moveItems([String], from: String)
    case removeItems([String], from: String)
    case dropItems([String], to: String, from: String?)
    case importArxiv(id: String, title: String, suggested: [String])
    case quickImportArxiv(id: String, title: String, folderKey: String)
    case trashItems([String])
    case importPDFs
    case readPDF(URL, title: String)
}

struct PaperRecView: View {
    @ObservedObject var client: PaperRecClient
    @ObservedObject var styleState: PaperStyleState
    @StateObject private var recommendFeed = RecommendFeed()
    @State private var library = Library()
    @State private var profile = LibraryProfile(library: Library())
    @State private var mode: ResearchMode = .notes
    @State private var scope: Scope = .recommend
    @State private var expanded: Set<String> = []
    @State private var sidebarOpen = true
    @State private var sidebarWidth: CGFloat = 236
    @State private var sheet: Sheet?
    @State private var confirm: Confirmation?
    @State private var reading: PDFReading?
    @State private var loadingPDF: String?
    @State private var failure: String?
    let shelf: OnlineShelf
    let notion: NotionPage

    init(client: PaperRecClient, notion: NotionPage, shelf: OnlineShelf, styleState: PaperStyleState) {
        self.client = client
        self.notion = notion
        self.shelf = shelf
        self.styleState = styleState
    }

    var body: some View {
        let theme = styleState.theme
        ZStack {
            workspace(theme)
            if let reading {
                PDFReaderView(reading: reading, style: theme.reader, back: "科研").id(ObjectIdentifier(reading))
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            }
            if let loadingPDF {
                VStack {
                    Spacer()
                    HStack(spacing: PaperStyle.s2) {
                        ProgressView().controlSize(.small)
                        Text("正在加载《\(loadingPDF)》…").font(theme.captionFont).foregroundStyle(theme.ink).lineLimit(1)
                    }
                    .padding(.horizontal, PaperStyle.s4).padding(.vertical, PaperStyle.s2)
                    .panel(theme)
                    .padding(.bottom, PaperStyle.s4)
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: reading.map(ObjectIdentifier.init))
        .onDisappear { reading?.close(restoreWindow: false) }
        .alert(failure ?? "", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {}
    }

    private func workspace(_ theme: PaperTheme) -> some View {
        VStack(spacing: 0) {
            topBar(theme)
            if mode == .notes {
                HostedView(view: notion.view)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                papers(theme)
            }
        }
        .background(theme.canvas)
        .ignoresSafeArea()
        .tint(theme.accent)
        .environment(\.paperTheme, theme)
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .onAppear(perform: reload)
        .onChange(of: client.ready) { _, ready in if ready { reload() } }
        .onChange(of: client.revision) { _, _ in reload() }
        .sheet(item: $sheet) { sheet in
            sheetView(sheet).environment(\.paperTheme, theme).tint(theme.accent)
        }
        .confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
                            titleVisibility: .visible, presenting: confirm) { request in
            Button(request.verb, role: request.destructive ? .destructive : nil) {
                Task { await client.write(request.operation, request.body, label: request.label) }
            }
        } message: { request in Text(request.detail) }
    }

    private func topBar(_ theme: PaperTheme) -> some View {
        ZStack {
            HStack(spacing: PaperStyle.s2) {
                Spacer(minLength: 0)
                if let busy = client.busy {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(busy).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: theme.smallRadius))
                    .overlay(RoundedRectangle(cornerRadius: theme.smallRadius).strokeBorder(theme.line, lineWidth: theme.borderWidth))
                }
            }
            .padding(.leading, PaperStyle.lights).padding(.trailing, PaperStyle.s3)

            ModeSwitch(mode: $mode)
        }
        .frame(height: PaperStyle.titlebar)
        .background(theme.shelf)
        .overlay(alignment: .bottom) { Rectangle().fill(theme.line).frame(height: theme.borderWidth) }
    }

    private func papers(_ theme: PaperTheme) -> some View {
        HStack(spacing: 0) {
            Sidebar(library: library, scope: $scope, expanded: $expanded, open: $sidebarOpen, send: send)
                .frame(width: sidebarOpen ? sidebarWidth : 42)
            if sidebarOpen {
                SidebarDivider(width: $sidebarWidth, range: 190...340)
            } else {
                Rectangle().fill(theme.line).frame(width: theme.borderWidth)
            }
            detail(theme)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.canvas)
        }
    }

    @ViewBuilder private func detail(_ theme: PaperTheme) -> some View {
        switch scope {
        case .recommend:
            RecommendPane(library: library, profile: profile, feed: recommendFeed, send: send)
        case .online(let site):
            OnlinePane(arxivIDs: library.arxivIDs, page: shelf.page(for: site), send: send).id(site.id)
        case .folder(let key):
            if client.ready {
                ItemsPane(client: client, library: library, profile: profile, folderKey: key, send: send)
            } else {
                ContentUnavailableView(client.error == nil ? "正在加载论文库…" : "论文库暂时无法打开", systemImage: "books.vertical")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func reload() {
        Task {
            guard let answer = try? await client.call(.library) else { return }
            library = Library(answer)
            profile = LibraryProfile(library: library)
            if case .folder(let key) = scope, library.folders[key] == nil {
                scope = library.roots.first.map(Scope.folder) ?? .recommend
            }
        }
    }

    private func send(_ command: Command) {
        switch command {
        case .newCollection(let parent): sheet = .name(.create(parent: parent))
        case .rename(let key): sheet = .name(.rename(key))
        case .moveCollection(let key): sheet = .pick(.moveCollection(key))
        case .merge(let key): sheet = .pick(.merge(key))
        case .addItems(let keys): sheet = .pick(.addItems(keys))
        case .moveItems(let keys, let from): sheet = .pick(.moveItems(keys, from: from))
        case .importArxiv(let id, let title, let suggested): sheet = .pick(.importArxiv(id: id, title: title, suggested: suggested))
        case .readPDF(let url, let title): Task { await read(url, title: title) }
        case .importPDFs:
            let paths = PDFFile.pick().map(\.path)
            guard !paths.isEmpty else { return }
            let add: [String] = if case .folder(let key) = scope { [key] } else { [] }
            Task { await client.write(.import_pdfs, ["paths": .strings(paths), "add": .strings(add)], label: "导入 \(paths.count) 个 PDF") }
        case .dropItems(let keys, let to, let from):
            let toName = Naming.leaf(library.folders[to]?.name ?? "")
            let fromName = from.map { Naming.leaf(library.folders[$0]?.name ?? "") }
            let verb = fromName == nil ? "添加" : "移动"
            let place = fromName.map { "从“\($0)”移到“\(toName)”" } ?? "添加到“\(toName)”"
            var body: JSONValue = ["keys": .strings(keys), "add": [.string(to)]]
            if let from { body["remove"] = [.string(from)] }
            confirm = Confirmation(title: "把 \(keys.count) 篇\(place)？", detail: "确认后写入文献库。", verb: verb, destructive: false, operation: .file_items, body: body,
                                   label: "\(verb) \(keys.count) 篇到“\(toName)”")
        case .quickImportArxiv(let id, let title, let folderKey):
            let name = Naming.leaf(library.folders[folderKey]?.name ?? "")
            confirm = Confirmation(title: "将 arXiv:\(id) 导入到“\(name)”？", detail: "\(title)\n确认后抓取元数据并写入文献库。", verb: "导入到“\(name)”", destructive: false,
                operation: .import_arxiv,
                body: ["id": .string(id), "add": [.string(folderKey)]],
                label: "导入 arXiv:\(id)"
            )
        case .trashCollections(let keys):
            let names = keys.compactMap { library.folders[$0]?.name }.map(Naming.leaf)
            let papers = Set(keys.flatMap { library.subtree($0) }).reduce(0) { $0 + (library.folders[$1]?.direct ?? 0) }
            confirm = Confirmation(title: keys.count == 1 ? "把“\(names.first ?? "")”移入回收站？" : "把 \(keys.count) 个分类移入回收站？",
                                   detail: papers > 0 ? "文献本身不会删除，仍在文库里。删除后无法撤销。" : "删除后无法撤销。",
                                   verb: "移入回收站", destructive: true, operation: .trash, body: ["resource": "collections", "keys": .strings(keys)],
                                   label: "删除 \(keys.count) 个分类")
        case .removeItems(let keys, let from):
            let name = Naming.leaf(library.folders[from]?.name ?? "")
            confirm = Confirmation(title: "把 \(keys.count) 篇移出“\(name)”？", detail: "移出分类后文献仍保留在其余分类中。",
                                   verb: "移出", destructive: true, operation: .file_items, body: ["keys": .strings(keys), "remove": [.string(from)]],
                                   label: "移出 \(keys.count) 篇")
        case .trashItems(let keys):
            confirm = Confirmation(title: "把 \(keys.count) 篇文献移入回收站？", detail: "连同 PDF 一起进入文库回收站，删除后无法撤销。",
                                   verb: "移入回收站", destructive: true, operation: .trash, body: ["resource": "items", "keys": .strings(keys)],
                                   label: "删除 \(keys.count) 篇")
        }
    }

    private func read(_ url: URL, title: String) async {
        guard loadingPDF == nil else { return }
        if !url.isFileURL { loadingPDF = title }
        defer { loadingPDF = nil }
        do {
            let document = url.isFileURL ? try PDFFile.open(url)
                : try PDFFile.open(data: try await URLSession.shared.data(from: url).0, name: title)
            let next = PDFReading(title: title, document: document, stage: ScrollStage(document: document, background: styleState.theme.paperColor))
            next.onClose = { [reading = $reading] in
                reading.wrappedValue?.close()
                reading.wrappedValue = nil
            }
            reading = next
        } catch {
            failure = "《\(title)》打不开：\(error.localizedDescription)"
        }
    }

    @ViewBuilder private func sheetView(_ sheet: Sheet) -> some View {
        switch sheet {
        case .name(let request): NameSheet(client: client, library: library, request: request) { self.sheet = nil }
        case .pick(let request): CollectionPicker(client: client, library: library, profile: profile, request: request) { self.sheet = nil }
        }
    }
}

enum Sheet: Identifiable {
    case name(NameRequest), pick(PickRequest)
    var id: String { if case .name = self { "name" } else { "pick" } }
}

struct Confirmation {
    let title: String, detail: String, verb: String
    var destructive = true
    let operation: PaperOperation
    let body: JSONValue, label: String
}
