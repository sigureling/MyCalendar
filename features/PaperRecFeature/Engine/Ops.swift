import Foundation
import PDFKit
import FeatureKit

struct FolderRow {
    var id: String
    var parent: String
    var name: String

    var json: [String: JSONValue] { ["id": .string(id), "parent": .string(parent), "name": .string(name)] }
}

struct Filing {
    let key: String
    var add: [String] = []
    var remove: [String] = []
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
        for key in keys {
            var current = try folder(tx, key)
            if !parent.isEmpty, try tx.subtree(key).contains(parent) {
                throw PaperError("collection_cycle", "不能移到自己或自己的子分类里")
            }
            if let other = try tx.siblings(parent)[current.name], other != key {
                throw PaperError("collection_name_collision", "目标里已有“\(current.name)”")
            }
            current.parent = parent
            try tx.put(.folders, current.json)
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
        let links = try tx.all("SELECT paper FROM memberships WHERE folder=?", [.string(source)])
        for link in links {
            try tx.put(.memberships, ["paper": link["paper"], "folder": .string(target)])
            try tx.delete(.memberships, ["paper": link["paper"], "folder": .string(source)])
        }
        try tx.delete(.folders, ["id": .string(source)])
        return ["collections": .int(children.count), "items": .int(links.count)]
    }

    static func trashFolders(_ tx: LibraryTx, keys: [String]) throws -> JSONValue {
        guard !keys.isEmpty else { throw PaperError("invalid_params", "没有要移除的分类") }
        var ids = Set<String>()
        for key in keys {
            _ = try folder(tx, key)
            ids.formUnion(try tx.subtree(key))
        }
        for id in ids { try tx.delete(.folders, ["id": .string(id)]) }
        return ["trashed": .int(ids.count)]
    }

    static func trashPapers(_ tx: LibraryTx, ids: [String]) throws -> JSONValue {
        guard !ids.isEmpty else { throw PaperError("invalid_params", "没有要移入回收站的文献") }
        for id in ids {
            let paper = try self.paper(tx, id)
            try tx.delete(.papers, ["id": .string(id)])
            let pdf = paper["pdf"].string
            if !pdf.isEmpty, try tx.paper(pdf: pdf) == nil {
                try tx.moveFile(pdf, to: "trash/\(id).pdf")
            }
        }
        return ["trashed": .int(ids.count)]
    }

    static func fileItems(_ tx: LibraryTx, _ filings: [Filing]) throws -> JSONValue {
        guard !filings.isEmpty, filings.contains(where: { !$0.add.isEmpty || !$0.remove.isEmpty }) else {
            throw PaperError("invalid_params", "没有要归类的文献")
        }
        for filing in filings {
            _ = try paper(tx, filing.key)
            for target in filing.add { _ = try folder(tx, target) }
        }
        for filing in filings {
            for target in filing.add {
                try tx.put(.memberships, ["paper": .string(filing.key), "folder": .string(target)])
            }
            for target in filing.remove {
                try tx.delete(.memberships, ["paper": .string(filing.key), "folder": .string(target)])
            }
        }
        return [:]
    }

    private static let addedFormat = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    static func insertPaper(_ tx: LibraryTx, _ fields: [String: JSONValue], folders: [String]) throws -> String {
        let id = newID()
        let defaults: [String: JSONValue] = [
            "title": "", "authors": "[]", "date": "", "arxiv": .null,
            "pdf": .null, "added": .string(Date().formatted(addedFormat)),
        ]
        var row = defaults.merging(fields) { _, new in new }
        row["id"] = .string(id)
        try tx.put(.papers, row)
        for target in folders { try tx.put(.memberships, ["paper": .string(id), "folder": .string(target)]) }
        return id
    }

    static func importPDFs(_ tx: LibraryTx, urls: [URL], add: [String]) throws -> JSONValue {
        for target in add { _ = try folder(tx, target) }
        var keys: [String] = [], imported = 0
        for url in urls {
            let pdf = try tx.importPDF(url)
            if let existing = try tx.paper(pdf: pdf) {
                keys.append(existing)
                for target in add { try tx.put(.memberships, ["paper": .string(existing), "folder": .string(target)]) }
            } else {
                let title = PDFDocument(url: url).flatMap { PDFFile.attribute($0, .titleAttribute) } ?? url.deletingPathExtension().lastPathComponent
                keys.append(try insertPaper(tx, ["title": .string(title), "pdf": .string(pdf)], folders: add))
                imported += 1
            }
        }
        return ["keys": .strings(keys), "imported": .int(imported)]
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
        do { return try await transport(HTTP.request(url)) }
        catch { throw PaperError(code, "无法连接 \(site)") }
    }

    static func folder(_ tx: LibraryTx, _ id: String) throws -> FolderRow {
        guard let row = try tx.row(.folders, ["id": .string(id)]) else {
            throw PaperError("object_missing", "分类不存在，请刷新")
        }
        return FolderRow(id: row["id"]?.string ?? "", parent: row["parent"]?.string ?? "", name: row["name"]?.string ?? "")
    }

    static func paper(_ tx: LibraryTx, _ id: String) throws -> JSONValue {
        guard let row = try tx.row(.papers, ["id": .string(id)]) else { throw PaperError("object_missing", "文献不存在，请刷新") }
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
