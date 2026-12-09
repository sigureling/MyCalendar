import SwiftUI
import WebKit
import FeatureKit

struct OnlinePane: View {
    @Environment(\.paperTheme) private var theme
    @ObservedObject var client: PaperRecClient
    let library: Library
    let profile: LibraryProfile
    @ObservedObject var page: WebPage
    let send: (Command) -> Void
    @State private var importing: Paper?

    struct Paper: Identifiable { let id: String; let title: String }

    private var site: OnlineSite { page.site }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let error = page.loadError {
                PaperErrorStrip(message: error, retry: { page.reload() }, dismiss: { page.loadError = nil })
            }
            HostedView(view: page.view)
        }
        .onAppear {
            let importingState = _importing
            page.onImport = { id, title in importingState.wrappedValue = Paper(id: id, title: title) }
            page.onOpenPDF = { url, title in send(.readPDF(url, title: title)) }
            page.mark(library.arxivIDs)
        }
        .onDisappear {
            page.onImport = nil
            page.onOpenPDF = nil
        }
        .onChange(of: library.arxivIDs) { _, ids in page.mark(ids) }
        .sheet(item: $importing) { paper in
            CollectionPicker(client: client, library: library, profile: profile, request: .importArxiv(id: paper.id, title: paper.title)) { importing = nil }
        }
    }

    private var section: OnlineSite.Section? { site.section(of: page.url) }

    private var header: some View {
        HStack(alignment: .center, spacing: PaperStyle.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name).font(theme.titleFont).foregroundStyle(theme.ink).lineLimit(1)
                Text(subtitle).font(theme.captionFont).foregroundStyle(theme.secondaryInk).lineLimit(1).truncationMode(.tail)
            }
            Spacer(minLength: PaperStyle.s4)
            if page.loading { ProgressView().controlSize(.small) }
            if section == nil, page.url != nil {
                Button(action: backToList) { Label("返回列表", systemImage: "chevron.left") }.help("回到列表")
            }
            if site.sections.count > 1 {
                Menu {
                    ForEach(site.sections, id: \.self) { item in
                        let label = item.code.isEmpty ? item.name : item.name + "  " + item.code
                        Button { page.view.load(URLRequest(url: item.url)) } label: {
                            if item == section { Label(label, systemImage: "checkmark") } else { Text(label) }
                        }
                    }
                } label: {
                    Label("栏目", systemImage: "square.grid.2x2")
                }
                .fixedSize().help("换一个栏目")
            }
        }
        .buttonStyle(.bordered).controlSize(.regular).paneHeader(theme)
    }

    private func backToList() {
        let view = page.view
        if let item = view.backForwardList.backList.last(where: { site.section(of: $0.url) != nil }) { view.go(to: item) }
        else { view.load(URLRequest(url: site.home)) }
    }

    private var subtitle: String {
        if let section { return site.importable ? "\(section.name) · \(section.code) 今日新论文" : section.name }
        let title = page.title.replacing(/^\[[^\]]+\]\s*/, with: "")
        guard !site.titleSuffix.isEmpty, title.hasSuffix(site.titleSuffix) else { return title }
        return String(title.dropLast(site.titleSuffix.count)).trimmingCharacters(in: CharacterSet(charactersIn: " |"))
    }
}

@MainActor
final class OnlineShelf {
    private static let keeping = 3
    private var pages: [String: WebPage] = [:]
    private var order: [String] = []
    private var theme = PaperTheme.fallback

    func page(for site: OnlineSite) -> WebPage {
        order.removeAll { $0 == site.id }
        order.append(site.id)
        if let page = pages[site.id] { return page }
        let page = WebPage(site: site, theme: theme)
        pages[site.id] = page
        while order.count > Self.keeping { pages.removeValue(forKey: order.removeFirst())?.close() }
        return page
    }

    func applyStyle(_ theme: PaperTheme) {
        self.theme = theme
        for page in pages.values { page.applyStyle(theme) }
    }

    func close() {
        for page in pages.values { page.close() }
        pages.removeAll()
        order.removeAll()
    }
}

@MainActor
final class WebPage: NSObject, ObservableObject, WKUIDelegate, WKNavigationDelegate {
    let site: OnlineSite
    let view: WKWebView
    @Published var title = ""
    @Published var url: URL?
    @Published var loading = false
    @Published var loadError: String?
    var onImport: ((_ id: String, _ title: String) -> Void)?
    var onOpenPDF: ((_ url: URL, _ title: String) -> Void)?
    private var theme: PaperTheme
    private var libraryIDs: Set<String> = []
    private var pageIDs: Set<String> = []
    private var marked: Set<String> = []
    private var watches: [NSKeyValueObservation] = []

    init(site: OnlineSite, theme: PaperTheme = .fallback) {
        self.site = site
        self.theme = theme
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(WebStyles.script)
        if site.importable { configuration.userContentController.addUserScript(ImportBridge.script) }
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        if site.importable { configuration.userContentController.add(Relay(self), name: ImportBridge.channel) }
        view.allowsBackForwardNavigationGestures = true
        view.uiDelegate = self
        view.navigationDelegate = self
        applyStyle(theme)
        watches = [view.observe(\.title) { [weak self] v, _ in MainActor.assumeIsolated { self?.title = v.title ?? "" } },
            view.observe(\.url) { [weak self] v, _ in MainActor.assumeIsolated { self?.url = v.url } },
            view.observe(\.isLoading) { [weak self] v, _ in MainActor.assumeIsolated { self?.loading = v.isLoading } },
        ]
        view.load(URLRequest(url: site.home))
    }

    func reload() {
        loadError = nil
        if view.url != nil { view.reload() } else { view.load(URLRequest(url: site.home)) }
    }

    func applyStyle(_ theme: PaperTheme) {
        self.theme = theme
        view.underPageBackgroundColor = theme.paperColor
        let css = WebStyles.paletteCSS(theme: theme)
        let encoded = String(decoding: (try? JSONEncoder().encode(css)) ?? Data("\"\"".utf8), as: UTF8.self)
        let js = "(function(){var s=document.getElementById('pr-theme');if(!s){s=document.createElement('style');s.id='pr-theme';(document.head||document.documentElement).appendChild(s);}s.textContent=\(encoded);})();"
        view.evaluateJavaScript(js)
    }

    func close() {
        onImport = nil
        onOpenPDF = nil
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.configuration.userContentController.removeAllUserScripts()
        view.configuration.userContentController.removeScriptMessageHandler(forName: ImportBridge.channel)
        watches.forEach { $0.invalidate() }
        watches.removeAll()
    }

    func mark(_ ids: Set<String>) {
        guard site.importable else { return }
        libraryIDs = ids
        sendMarks()
    }

    private func sendMarks() {
        let fresh = libraryIDs.intersection(pageIDs).sorted()
        guard Set(fresh) != marked else { return }
        marked = Set(fresh)
        ImportBridge.mark(fresh, in: view)
    }

    fileprivate func receive(_ message: WKScriptMessage) {
        guard OnlineSite.arxiv.owns(host: message.frameInfo.securityOrigin.host),
              let body = message.body as? [String: Any] else { return }
        if body["ready"] != nil {
            pageIDs = Set((body["ids"] as? [Any])?.compactMap { $0 as? String } ?? [])
            marked = []
            sendMarks()
        } else if let id = body["id"] as? String, ArxivPaper.id(from: id) != nil { onImport?(id, body["title"] as? String ?? id) }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loadError = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadError = nil
        applyStyle(theme)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        recordFailure(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        recordFailure(error)
    }

    private func recordFailure(_ error: Error) {
        let ns = error as NSError
        if ns.code == NSURLErrorCancelled || (ns.domain == "WebKitErrorDomain" && ns.code == 102) { return }
        loadError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        openedPDF(navigationAction) ? .cancel : .allow
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if !openedPDF(navigationAction), navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    private func openedPDF(_ action: WKNavigationAction) -> Bool {
        guard let url = action.request.url else { return false }
        let path = url.path.lowercased()
        guard path.hasSuffix(".pdf") || OnlineSite.arxiv.owns(url) && path.hasPrefix("/pdf/") else { return false }
        onOpenPDF?(url, Self.pdfTitle(for: url, fallback: title))
        return true
    }

    private static func pdfTitle(for url: URL, fallback: String) -> String {
        if let id = ArxivPaper.id(from: url.absoluteString) {
            if let current = ArxivPaper.id(from: fallback), current == id {
                let cleaned = fallback.replacing(/^\[[^\]]+\]\s*/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty { return cleaned }
            }
            return "arXiv:" + id
        }
        let base = url.deletingPathExtension().lastPathComponent
        return base.isEmpty ? (fallback.isEmpty ? "PDF" : fallback) : base
    }
}

@MainActor private final class Relay: NSObject, WKScriptMessageHandler {
    weak var target: WebPage?
    init(_ target: WebPage) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message)
    }
}
