import Foundation

struct OnlineSite: Hashable, Identifiable {
    struct Section: Hashable {
        let name: String
        let code: String
        let url: URL

        var host: String { url.host() ?? "" }

        func matches(_ url: URL) -> Bool {
            guard let host = url.host(), OnlineSite.sameSite(self.host, host) else { return false }
            return OnlineSite.path(url) == OnlineSite.path(self.url)
        }
    }

    enum Look: Hashable {
        case arxiv, anthropicBlog
    }

    let id: String
    let name: String
    let icon: String
    let look: Look
    var titleSuffix = ""
    let importable: Bool
    let sections: [Section]

    var home: URL { sections[0].url }

    func owns(_ url: URL?) -> Bool { url?.host().map(owns(host:)) ?? false }
    func owns(host: String) -> Bool { sections.contains { OnlineSite.sameSite($0.host, host) } }

    func section(of url: URL?) -> Section? {
        guard let url else { return nil }
        return sections.first { $0.matches(url) }
    }

    static func path(_ url: URL) -> String {
        let p = url.path()
        return p.count > 1 && p.hasSuffix("/") ? String(p.dropLast()) : p
    }

    static func sameSite(_ a: String, _ b: String) -> Bool {
        a == b || a.hasSuffix("." + b) || b.hasSuffix("." + a)
    }

    static let arxiv = OnlineSite(id: "arxiv", name: "arXiv", icon: "doc.text.magnifyingglass", look: .arxiv, importable: true,
        sections: [("cs.LG", "机器学习"), ("cs.AI", "人工智能"), ("cs.CL", "计算语言学"), ("cs.CV", "计算机视觉"), ("cs.RO", "机器人"), ("stat.ML", "统计机器学习"), ("q-bio.NC", "神经与认知")]
            .map { Section(name: $1, code: $0, url: URL(string: "https://arxiv.org/list/\($0)/new")!) })

    static let research = OnlineSite(id: "research", name: "Anthropic 研究", icon: "text.book.closed", look: .anthropicBlog,
        titleSuffix: "Anthropic", importable: false,
        sections: [Section(name: "全部文章", code: "", url: URL(string: "https://www.anthropic.com/research")!)])

    static let all = [arxiv, research]
}
