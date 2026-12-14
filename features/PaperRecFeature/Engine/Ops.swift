import Foundation
import PDFKit
import FeatureKit

struct FolderRow {
    var id: String
    var parent: String
    var name: String

    var json: [String: JSONValue] { ["id": .string(id), "parent": .string(parent), "name": .string(name)] }
}

enum Ops {
    static func createFolder(_ tx: LibraryTx, parent: String, name: String) throws -> JSONValue {
        let name = try validName(name)
        if !parent.isEmpty { _ = try folder(tx, parent) }
        if let existing = try tx.siblings(parent)[name] { return ["key": .string(existing), "created": 0] }
        let id = newID()
        try tx.put(.folders, FolderRow(id: id, parent: parent, name: name).json)
        return ["key": .string(id), "created": 1]
    }

    static func renameFolder(_ tx: LibraryTx, key: String, name: String) throws -> JSONValue {
        let name = try validName(name)
        var current = try folder(tx, key)
        if let other = try tx.siblings(current.parent)[name], other != key {
            throw PaperError("collection_name_collision", "同一层已有“\(name)”")
        }
        current.name = name
        try tx.put(.folders, current.json)
        return ["key": .string(key)]
    }

    static func moveFolders(_ tx: LibraryTx, keys: [String], parent: String) throws -> JSONValue {
        if !parent.isEmpty { _ = try folder(tx, parent) }
        var taken = try tx.siblings(parent)
        for key in keys {
            var current = try folder(tx, key)
            if !parent.isEmpty, try tx.subtree(key).contains(parent) {
                throw PaperError("collection_cycle", "不能移到自己或自己的子分类里")
            }
            if let other = taken[current.name], other != key {
                throw PaperError("collection_name_collision", "目标里已有“\(current.name)”")
            }
            current.parent = parent
            try tx.put(.folders, current.json)
            taken[current.name] = key
        }
        return ["moved": .int(keys.count)]
    }

    static func mergeFolder(_ tx: LibraryTx, source: String, target: String) throws -> JSONValue {
        guard source != target else { throw PaperError("invalid_params", "请选择另一个分类") }
        _ = try folder(tx, source)
        _ = try folder(tx, target)
        if try tx.subtree(source).contains(target) { throw PaperError("collection_cycle", "不能合并到自己的子分类里") }
        let children = try tx.folders().filter { $0["parent"].string == source }
        let taken = try tx.siblings(target)
        if let clash = children.first(where: { taken[$0["name"].string] != nil }) {
            throw PaperError("collection_name_collision", "目标里已有同名子分类“\(clash["name"].string)”")
        }
        for var child in children {
            child["parent"] = .string(target)
            try tx.put(.folders, child.object)
        }
        let moved = try tx.all("SELECT id FROM papers WHERE folder=?", [.string(source)]).count
        try tx.all("UPDATE papers SET folder=?, rank=NULL WHERE folder=?", [.string(target), .string(source)])
        try tx.delete(.folders, source)
        return ["collections": .int(children.count), "items": .int(moved)]
    }

    static func deleteFolders(_ tx: LibraryTx, keys: [String]) throws -> JSONValue {
        guard !keys.isEmpty else { throw PaperError("invalid_params", "没有要删除的分类") }
        var ids = Set<String>()
        for key in keys {
            _ = try folder(tx, key)
            ids.formUnion(try tx.subtree(key))
        }
        let marks = ids.map { _ in "?" }.joined(separator: ",")
        let papers = try tx.all("SELECT id FROM papers WHERE folder IN (\(marks))", ids.map { .string($0) }).map { $0["id"].string }
        if !papers.isEmpty { _ = try deletePapers(tx, ids: papers) }
        for id in ids { try tx.delete(.folders, id) }
        return ["collections": .int(ids.count), "items": .int(papers.count)]
    }

    static func deletePapers(_ tx: LibraryTx, ids: [String]) throws -> JSONValue {
        guard !ids.isEmpty else { throw PaperError("invalid_params", "没有要删除的文献") }
        let marks = ids.map { _ in "?" }.joined(separator: ",")
        let stored = try tx.all("SELECT id, pdf FROM papers WHERE id IN (\(marks))", ids.map { .string($0) })
        var pdfs = Dictionary(stored.map { ($0["id"].string, $0["pdf"].string) }, uniquingKeysWith: { first, _ in first })
        for id in ids {
            guard let pdf = pdfs.removeValue(forKey: id) else { throw PaperError("object_missing", "文献不存在，请刷新") }
            try tx.delete(.papers, id)
            if !pdf.isEmpty { tx.removeFile(pdf) }
        }
        return ["deleted": .int(ids.count)]
    }

    static func movePapers(_ tx: LibraryTx, ids: [String], to target: String) throws -> JSONValue {
        guard !ids.isEmpty else { throw PaperError("invalid_params", "没有要移动的文献") }
        _ = try folder(tx, target)
        for id in ids {
            _ = try paper(tx, id)
            try tx.all("UPDATE papers SET folder=?, rank=NULL WHERE id=? AND folder<>?", [.string(target), .string(id), .string(target)])
        }
        return ["moved": .int(ids.count)]
    }

    static func reorder(_ tx: LibraryTx, folder key: String, ids: [String]) throws -> JSONValue {
        _ = try folder(tx, key)
        for (rank, id) in ids.enumerated() {
            try tx.all("UPDATE papers SET rank=? WHERE id=? AND folder=?", [.int(rank), .string(id), .string(key)])
        }
        return ["ordered": .int(ids.count)]
    }

    private static let addedFormat = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    static func insertPaper(_ tx: LibraryTx, _ fields: [String: JSONValue], folder target: String, pdf: URL? = nil) throws -> String {
        _ = try folder(tx, target)
        let id = newID()
        var row: [String: JSONValue] = ["title": "", "authors": "[]", "date": "", "arxiv": .null,
                                        "pdf": .null, "added": .string(Date().formatted(addedFormat))]
        row.merge(fields) { _, new in new }
        row["id"] = .string(id)
        row["folder"] = .string(target)
        if let pdf { row["pdf"] = .string(try tx.importPDF(pdf, as: id)) }
        try tx.put(.papers, row)
        return id
    }

    static func importPDFs(_ tx: LibraryTx, urls: [URL], folder target: String) throws -> JSONValue {
        let keys = try urls.map { url in
            let title = PDFDocument(url: url).flatMap { PDFFile.attribute($0, .titleAttribute) } ?? url.deletingPathExtension().lastPathComponent
            return try insertPaper(tx, ["title": .string(title)], folder: target, pdf: url)
        }
        return ["keys": .strings(keys)]
    }

    static func fetchArxiv(_ transport: HTTPTransport, categories: [String], query: String) async throws -> [ArxivEntry] {
        ArxivPaper.parseFeed(try await fetch(transport, LibraryProfile.arxivSearchURL(categories: categories, query: query), "arxiv_unreachable", "arXiv"))
    }

    static func fetchHFPapers(_ transport: HTTPTransport) async throws -> [ArxivEntry] {
        HFPapers.parse(try await fetch(transport, HFPapers.url, "hf_unreachable", "Hugging Face"))
    }

    private static func fetch(_ transport: HTTPTransport, _ url: URL, _ code: String, _ site: String) async throws -> Data {
        let response = try await get(transport, url, code, site)
        guard response.status == 200 else { throw PaperError(code, "\(site) 返回状态 \(response.status)") }
        return response.body
    }

    static func get(_ transport: HTTPTransport, _ url: URL, _ code: String, _ site: String) async throws -> HTTPResponse {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("MyCalendar-Shufang/1.0", forHTTPHeaderField: "User-Agent")
        do { return try await transport(request) }
        catch { throw PaperError(code, "无法连接 \(site)") }
    }

    static func folder(_ tx: LibraryTx, _ id: String) throws -> FolderRow {
        guard let row = try tx.row(.folders, id) else {
            throw PaperError("object_missing", "分类不存在，请刷新")
        }
        return FolderRow(id: row["id"]?.string ?? "", parent: row["parent"]?.string ?? "", name: row["name"]?.string ?? "")
    }

    static func paper(_ tx: LibraryTx, _ id: String) throws -> JSONValue {
        guard let row = try tx.row(.papers, id) else { throw PaperError("object_missing", "文献不存在，请刷新") }
        return .object(row)
    }

    static func validName(_ raw: String) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.contains("/"), !name.contains("\0") else {
            throw PaperError("invalid_params", "分类名不能为空，也不能含“/”")
        }
        return name
    }
}
