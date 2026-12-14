import Foundation

struct ArxivPaper: Equatable, Hashable, Sendable {
    var id: String
    var title: String
    var authors: [String]
    var abstract: String
    var published: String

    static func id(from raw: String) -> String? {
        guard let m = raw.firstMatch(of: /(?i)(?:arxiv\.org\/(?:abs|pdf)\/|arxiv:\s*|^\s*)(\d{4}\.\d{4,5}|[a-z\-]+(?:\.[A-Z]{2})?\/\d{7})(?:v\d+)?/)
        else { return nil }
        return String(m.1)
    }

    static func parse(_ data: Data) -> ArxivPaper? { parseFeed(data).first?.paper }

    static func parseFeed(_ data: Data) -> [ArxivEntry] {
        guard let doc = try? XMLDocument(data: data),
              let nodes = try? doc.nodes(forXPath: "//*[local-name()='entry']") else { return [] }
        return nodes.compactMap { ($0 as? XMLElement).flatMap(parseEntry) }
    }

    private static func parseEntry(_ entry: XMLElement) -> ArxivEntry? {
        var text: [String: String] = [:], authors: [String] = [], primary = "", category = ""
        for case let child as XMLElement in entry.children ?? [] {
            switch child.localName ?? "" {
            case "author":
                authors += (child.children ?? []).compactMap { $0 as? XMLElement }.filter { $0.localName == "name" }
                    .compactMap { $0.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            case "primary_category":
                if primary.isEmpty { primary = child.attribute(forName: "term")?.stringValue ?? "" }
            case "category":
                if category.isEmpty { category = child.attribute(forName: "term")?.stringValue ?? "" }
            case let name:
                if text[name] == nil { text[name] = (child.stringValue ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            }
        }
        guard let id = id(from: text["id"] ?? ""), let title = text["title"], !title.isEmpty else { return nil }
        let paper = ArxivPaper(id: id, title: title, authors: authors, abstract: text["summary"] ?? "", published: String((text["published"] ?? "").prefix(10)))
        return ArxivEntry(paper: paper, primaryCategory: primary.isEmpty ? category : primary)
    }

    var url: String { "https://arxiv.org/abs/" + id }
    var pdfURL: String { "https://arxiv.org/pdf/" + id }

    var fields: [String: JSONValue] {
        ["title": .string(title), "authors": .string(JSONValue.strings(authors).json),
         "date": .string(published), "arxiv": .string(id)]
    }
}

struct ArxivEntry: Identifiable, Hashable, Sendable {
    let paper: ArxivPaper
    let primaryCategory: String
    var upvotes: Int? = nil
    var id: String { paper.id }
}
