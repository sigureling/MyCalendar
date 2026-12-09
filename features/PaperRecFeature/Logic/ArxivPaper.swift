import Foundation

struct ArxivPaper: Equatable {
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
        func text(_ name: String) -> String {
            let node = (try? entry.nodes(forXPath: "*[local-name()='\(name)']"))?.first
            return (node?.stringValue ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        func term(_ name: String) -> String {
            ((try? entry.nodes(forXPath: "*[local-name()='\(name)']"))?.first as? XMLElement)?.attribute(forName: "term")?.stringValue ?? ""
        }
        let title = text("title")
        guard let id = id(from: text("id")), !title.isEmpty else { return nil }
        let authors = ((try? entry.nodes(forXPath: "*[local-name()='author']/*[local-name()='name']")) ?? [])
            .compactMap { $0.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let primary = term("primary_category")
        let paper = ArxivPaper(id: id, title: title, authors: authors, abstract: text("summary"),
                               published: String(text("published").prefix(10)))
        return ArxivEntry(paper: paper, primaryCategory: primary.isEmpty ? term("category") : primary)
    }

    var url: String { "https://arxiv.org/abs/" + id }
    var pdfURL: String { "https://arxiv.org/pdf/" + id }

    var fields: [String: JSONValue] {
        ["title": .string(title), "authors": .string(JSONValue.strings(authors).json),
         "date": .string(published), "arxiv": .string(id)]
    }
}

struct ArxivEntry: Identifiable, Equatable, Hashable, Sendable {
    let paper: ArxivPaper
    let primaryCategory: String
    var upvotes: Int? = nil
    var id: String { paper.id }
}

extension ArxivPaper: Hashable, Sendable {}
