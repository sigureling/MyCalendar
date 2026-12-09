import Foundation

enum HFPapers {
    static let url = HTTP.url("https://huggingface.co/api/daily_papers", [("sort", "trending"), ("limit", "50")])

    private struct Item: Decodable {
        struct Paper: Decodable {
            struct Author: Decodable { let name: String }
            let id: String
            let title: String
            let summary: String?
            let publishedAt: String?
            let upvotes: Int?
            let authors: [Author]?
        }
        let paper: Paper
    }

    static func parse(_ data: Data, top: Int = 10) -> [ArxivEntry] {
        let items = (try? JSONDecoder().decode([Item].self, from: data)) ?? []
        let entries = items.compactMap { item -> ArxivEntry? in
            let p = item.paper
            guard let id = ArxivPaper.id(from: p.id) else { return nil }
            let paper = ArxivPaper(id: id, title: p.title.split(whereSeparator: \.isWhitespace).joined(separator: " "),
                                   authors: (p.authors ?? []).map(\.name), abstract: p.summary ?? "",
                                   published: String((p.publishedAt ?? "").prefix(10)))
            return ArxivEntry(paper: paper, primaryCategory: "", upvotes: p.upvotes ?? 0)
        }
        return Array(entries.sorted { ($0.upvotes ?? 0) > ($1.upvotes ?? 0) }.prefix(top))
    }
}
