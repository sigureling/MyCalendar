import Foundation

enum Scope: Hashable {
    case recommend
    case online(OnlineSite)
    case folder(String)
}

struct LibraryItem: Identifiable, Hashable {
    let id: String
    var title: String
    var authors: [String]
    var year: Int
    var date: String
    var folder: String
    var rank: Int?
    var pdfPath: String?
    var arxiv: String?
    var hasPDF: Bool { pdfPath != nil }

    var firstAuthor: String {
        guard let first = authors.first else { return "" }
        return authors.count > 1 ? first + " 等" : first
    }
    var yearText: String { year > 0 ? String(year) : "" }
}

struct LibraryFolder: Identifiable, Hashable {
    let id: String
    var name: String
    var parent: String?
    var path: String
    var children: [String] = []
    var direct = 0
    var total = 0
}

struct Library {
    var items: [LibraryItem] = []
    var folders: [String: LibraryFolder] = [:]
    private var byFolder: [String: [LibraryItem]] = [:]
    var roots: [String] = []
    var arxivIDs: Set<String> = []

    init() {}

    init(_ answer: JSONValue) {
        self.init(papers: answer["papers"].array, folders: answer["folders"].array)
    }

    init(papers raw: [JSONValue], folders rows: [JSONValue]) {
        var parents: [String: String] = [:], names: [String: String] = [:]
        for row in rows {
            let key = row["id"].string
            parents[key] = row["parent"].string
            names[key] = row["name"].string
        }
        func path(_ key: String) -> String {
            guard let parent = parents[key], !parent.isEmpty, names[parent] != nil else { return names[key] ?? key }
            return path(parent) + "/" + (names[key] ?? key)
        }
        for key in names.keys {
            let parent = parents[key].flatMap { names[$0] != nil ? $0 : nil }
            folders[key] = LibraryFolder(id: key, name: names[key] ?? key, parent: parent, path: path(key))
        }
        for key in folders.keys {
            if let parent = folders[key]?.parent { folders[parent]?.children.append(key) } else { roots.append(key) }
        }
        let order: (String, String) -> Bool = { [folders] a, b in
            (folders[a]?.name ?? "").localizedStandardCompare(folders[b]?.name ?? "") == .orderedAscending
        }
        roots.sort(by: order)
        for key in folders.keys { folders[key]?.children.sort(by: order) }

        items = raw.map { row in
            LibraryItem(id: row["id"].string, title: row["title"].string, authors: row["authors"].strings, year: Self.year(row["date"].string), date: row["date"].string,
                        folder: row["folder"].string, rank: row["rank"] == .null ? nil : row["rank"].int,
                        pdfPath: row["pdf_path"].nonEmpty, arxiv: row["arxiv"].nonEmpty)
        }
        .sorted { ($0.year, $0.date, $1.title) > ($1.year, $1.date, $0.title) }

        for item in items {
            if let id = item.arxiv { arxivIDs.insert(id) }
            guard folders[item.folder] != nil else { continue }
            folders[item.folder]?.direct += 1
            byFolder[item.folder, default: []].append(item)
            var next: String? = item.folder, seen = Set<String>()
            while let current = next, seen.insert(current).inserted {
                folders[current]?.total += 1
                next = folders[current]?.parent
            }
        }
        for (key, list) in byFolder {
            byFolder[key] = list.filter { $0.rank != nil }.sorted { $0.rank! < $1.rank! } + list.filter { $0.rank == nil }
        }
    }

    func treeOrder() -> [String] {
        var result: [String] = []
        func walk(_ keys: [String]) { for key in keys { result.append(key); walk(folders[key]?.children ?? []) } }
        walk(roots)
        return result
    }

    struct Row: Hashable { let key: String; let depth: Int; let hasChildren: Bool }

    func rows(expanded: Set<String>) -> [Row] {
        var result: [Row] = []
        func walk(_ keys: [String], depth: Int) {
            for key in keys {
                let children = folders[key]?.children ?? []
                result.append(Row(key: key, depth: depth, hasChildren: !children.isEmpty))
                if expanded.contains(key) { walk(children, depth: depth + 1) }
            }
        }
        walk(roots, depth: 0)
        return result
    }

    func subtree(_ key: String) -> Set<String> {
        var result: Set<String> = [], stack = [key]
        while let next = stack.popLast() {
            if result.insert(next).inserted { stack += folders[next]?.children ?? [] }
        }
        return result
    }

    func depth(_ key: String) -> Int {
        var depth = 0, next = folders[key]?.parent
        while let current = next, depth < 64 { depth += 1; next = folders[current]?.parent }
        return depth
    }

    func items(in scope: Scope) -> [LibraryItem] {
        switch scope {
        case .folder(let key): byFolder[key] ?? []
        case .recommend, .online: []
        }
    }

    static func reordered(_ ids: [String], moving: [String], before target: String) -> [String] {
        let moving = ids.filter(Set(moving).contains)
        guard !moving.isEmpty, !moving.contains(target) else { return ids }
        var rest = ids.filter { !moving.contains($0) }
        rest.insert(contentsOf: moving, at: rest.firstIndex(of: target) ?? rest.endIndex)
        return rest
    }

    static func year(_ raw: String) -> Int {
        raw.firstMatch(of: /\d{4}/).flatMap { Int($0.output) } ?? 0
    }
}
