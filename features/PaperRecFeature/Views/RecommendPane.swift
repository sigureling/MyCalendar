import SwiftUI
import AppKit

@MainActor
final class RecommendFeed: ObservableObject {
    @Published var entries: [ArxivEntry] = []
    @Published var hot: [ArxivEntry] = []
    @Published private(set) var rankedHot: [RecommendedPaper] = []
    @Published private(set) var rankedArxiv: [RecommendedPaper] = []
    @Published var loading = false
    @Published var error: String?
    private var lastRankKey: RankKey?

    struct RankKey: Equatable {
        let hotIDs: [String]
        let entryIDs: [String]
        let itemIDs: [String]
        let folders: [String: LibraryFolder]
    }

    func loadIfNeeded() async {
        guard entries.isEmpty, hot.isEmpty, !loading else { return }
        await refresh()
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        error = nil
        let cats = OnlineSite.arxiv.sections.prefix(3).map(\.code)
        async let arxiv = Self.load { try await Ops.fetchArxiv(HTTP.live, categories: cats, query: "") }
        async let trending = Self.load { try await Ops.fetchHFPapers(HTTP.live) }
        let (a, h) = await (arxiv, trending)
        var failures: [String] = []
        switch a { case .success(let list): entries = list; case .failure(let e): failures.append(e.localizedDescription) }
        switch h { case .success(let list): hot = list; case .failure(let e): failures.append(e.localizedDescription) }
        error = failures.isEmpty ? nil : failures.joined(separator: "；")
        loading = false
    }

    func rankKey(_ library: Library) -> RankKey {
        RankKey(hotIDs: hot.map(\.id), entryIDs: entries.map(\.id), itemIDs: library.items.map(\.id), folders: library.folders)
    }

    func rankIfNeeded(profile: LibraryProfile, library: Library) {
        let key = rankKey(library)
        guard key != lastRankKey else { return }
        lastRankKey = key
        let hotIDs = Set(hot.map(\.id))
        let uniqueArxiv = entries.filter { !hotIDs.contains($0.id) }
        rankedHot = profile.rank(hot, library: library).sorted { ($0.entry.upvotes ?? 0) > ($1.entry.upvotes ?? 0) }
        rankedArxiv = profile.rank(uniqueArxiv, library: library)
    }

    private static func load(_ fetch: @Sendable () async throws -> [ArxivEntry]) async -> Result<[ArxivEntry], Error> {
        do { return .success(try await fetch()) } catch { return .failure(error) }
    }
}

struct RecommendPane: View {
    @Environment(\.paperTheme) private var theme
    let library: Library
    let profile: LibraryProfile
    @ObservedObject var feed: RecommendFeed
    let send: (Command) -> Void
    @State private var expandedIDs: Set<String> = []

    var body: some View {
        VStack(spacing: 0) {
            PaneHeader(title: "今日推荐", subtitle: subtitle) {
                Button { Task { await feed.refresh() } } label: { Label("刷新", systemImage: "arrow.clockwise") }
                    .buttonStyle(PaperButtonStyle(compact: true))
                    .disabled(feed.loading)
                    .keyboardShortcut("r", modifiers: .command)
                    .help("刷新（⌘R）")
            }
            if let error = feed.error {
                PaperErrorStrip(message: error, retry: { Task { await feed.refresh() } })
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(theme.canvas)
        .task { await feed.loadIfNeeded() }
        .task(id: feed.rankKey(library)) { feed.rankIfNeeded(profile: profile, library: library) }
    }

    private var subtitle: String {
        guard !feed.rankedHot.isEmpty || !feed.rankedArxiv.isEmpty else { return "" }
        return "Hugging Face 热门 \(feed.rankedHot.count) 篇 · arXiv \(feed.rankedArxiv.count) 篇 · 结合 \(library.folders.count) 个分类排序"
    }

    @ViewBuilder private var content: some View {
        if feed.entries.isEmpty && feed.hot.isEmpty {
            if feed.loading {
                ProgressView("正在拉取 arXiv 与 Hugging Face 并匹配你的文库…")
            } else {
                ContentUnavailableView("暂无推荐论文", systemImage: "sparkles")
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PaperStyle.s3) {
                    if !feed.rankedHot.isEmpty {
                        sectionTitle("Hugging Face 热门", count: feed.rankedHot.count)
                        cards(feed.rankedHot)
                    }
                    if !feed.rankedArxiv.isEmpty {
                        sectionTitle("arXiv", count: feed.rankedArxiv.count)
                        cards(feed.rankedArxiv)
                    }
                }
                .frame(maxWidth: 880, alignment: .leading)
                .padding(.horizontal, PaperStyle.s6).padding(.vertical, PaperStyle.s4)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func sectionTitle(_ title: String, count: Int) -> some View {
        HStack(spacing: 6) {
            Text(title).font(theme.headingFont).tracking(0.6).foregroundStyle(theme.secondaryInk)
            Count(value: count)
        }
        .padding(.top, PaperStyle.s2)
    }

    private func cards(_ recs: [RecommendedPaper]) -> some View {
        ForEach(recs) { rec in
            RecommendCard(rec: rec, expanded: expandedIDs.contains(rec.id), toggleExpand: { expandedIDs.formSymmetricDifference([rec.id]) }, send: send)
        }
    }
}

private struct RecommendCard: View {
    @Environment(\.paperTheme) private var theme
    let rec: RecommendedPaper
    let expanded: Bool
    let toggleExpand: () -> Void
    let send: (Command) -> Void

    @State private var hovered = false

    private var canExpand: Bool { rec.paper.abstract.count > 140 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
        let highMatch = rec.score >= 2.2
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        if !rec.entry.primaryCategory.isEmpty {
                            Text(rec.entry.primaryCategory).font(theme.monoCaptionFont).foregroundStyle(theme.accent)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(theme.wash, in: RoundedRectangle(cornerRadius: theme.smallRadius, style: .continuous))
                        }
                        if let upvotes = rec.entry.upvotes {
                            Label("\(upvotes)", systemImage: "arrowtriangle.up.fill").font(theme.monoCaptionFont).foregroundStyle(theme.accent)
                                .help("Hugging Face 点赞数")
                        }
                        if !rec.paper.published.isEmpty {
                            Text(rec.paper.published).font(theme.monoCaptionFont).foregroundStyle(theme.secondaryInk)
                            Text("·").font(theme.monoCaptionFont).foregroundStyle(theme.faintInk)
                        }
                        Text("arXiv:" + rec.id).font(theme.monoCaptionFont).foregroundStyle(theme.secondaryInk)
                        if highMatch {
                            Label("高相关", systemImage: "sparkles").font(theme.captionFont.weight(.semibold)).foregroundStyle(theme.accent)
                        }
                    }
                    Text(rec.paper.title)
                        .font(theme.paperTitleFont)
                        .foregroundStyle(theme.ink)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                actionArea
            }

            if !rec.paper.authors.isEmpty {
                Text(rec.paper.authors.prefix(6).joined(separator: ", ") + (rec.paper.authors.count > 6 ? " 等" : ""))
                    .font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1)
            }

            if !rec.paper.abstract.isEmpty {
                Text(rec.paper.abstract)
                    .font(theme.bodyFont)
                    .foregroundStyle(theme.ink.opacity(0.82))
                    .lineSpacing(4.5)
                    .lineLimit(expanded ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)
                    .onTapGesture { if canExpand { toggleExpand() } }
            }

            footer
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .background {
            shape.fill(theme.surface).shadow(color: theme.shadow, radius: theme.shadowRadius, x: theme.shadowOffset.width, y: theme.shadowOffset.height)
        }
        .overlay(alignment: .leading) {
            if highMatch {
                Rectangle().fill(theme.accent).frame(width: 3).padding(.vertical, theme.cardRadius == 0 ? 0 : 8)
            }
        }
        .overlay(shape.strokeBorder(hovered ? theme.accent.opacity(0.55) : theme.line, lineWidth: theme.borderWidth))
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.14), value: hovered)
    }

    @ViewBuilder private var actionArea: some View {
        let choose = { send(.importArxiv(id: rec.id, title: rec.paper.title, suggested: rec.suggestions.map(\.folderID))) }
        HStack(spacing: 6) {
            if rec.inLibrary {
                Button(action: choose) { Label("已在文库", systemImage: "checkmark") }
                    .buttonStyle(PaperButtonStyle(compact: true)).help("已在文库中")
            } else if let top = rec.suggestions.first {
                Button {
                    send(.quickImportArxiv(id: rec.id, title: rec.paper.title, folderKey: top.folderID))
                } label: {
                    Label("导入「\(top.name)」", systemImage: "tray.and.arrow.down")
                }
                .buttonStyle(PaperButtonStyle(prominent: true, compact: true)).help("一键导入到推荐分类“\(top.path)”")
                PaperIconButton(symbol: "ellipsis", help: "选择其他分类导入…", size: 24, action: choose)
            } else {
                Button(action: choose) { Label("导入", systemImage: "plus") }
                    .buttonStyle(PaperButtonStyle(prominent: true, compact: true))
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if !rec.matchedTerms.isEmpty {
                Text("相关词：" + rec.matchedTerms.joined(separator: " · ")).font(theme.captionFont).foregroundStyle(theme.secondaryInk)
            }
            Spacer(minLength: 0)
            if canExpand {
                Button(expanded ? "收起" : "展开摘要") { toggleExpand() }
                    .foregroundStyle(theme.accent)
            }
            if let pdf = URL(string: rec.paper.pdfURL) {
                Button("PDF") { send(.readPDF(pdf, title: rec.paper.title)) }
                    .foregroundStyle(theme.accent)
            }
            if let abs = URL(string: rec.paper.url) {
                Button("arXiv") { NSWorkspace.shared.open(abs) }
                    .foregroundStyle(theme.secondaryInk)
            }
            if rec.entry.upvotes != nil, let hf = URL(string: "https://huggingface.co/papers/" + rec.id) {
                Button("Hugging Face") { NSWorkspace.shared.open(hf) }
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .buttonStyle(.plain).font(theme.captionFont.weight(.medium))
    }
}
