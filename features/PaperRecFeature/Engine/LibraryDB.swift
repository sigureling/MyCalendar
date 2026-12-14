import Foundation

func newID() -> String { UUID().uuidString.lowercased() }

enum LibraryTable: String {
    case papers, folders
}

final class LibraryDB {
    static let schema = """
    CREATE TABLE folders(id TEXT PRIMARY KEY, parent TEXT NOT NULL DEFAULT '', name TEXT NOT NULL, UNIQUE(parent, name));
    CREATE TABLE papers(id TEXT PRIMARY KEY, folder TEXT NOT NULL REFERENCES folders(id), title TEXT NOT NULL, authors TEXT NOT NULL,
        date TEXT NOT NULL DEFAULT '', arxiv TEXT, pdf TEXT, added TEXT NOT NULL, rank INTEGER);
    CREATE INDEX idx_papers_folder ON papers(folder);
    """

    let root: URL
    private let db: SQLiteConnection

    init(root: URL) throws {
        self.root = root
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("files"), withIntermediateDirectories: true)
        db = try SQLiteConnection(path: root.appendingPathComponent("library.sqlite").path)
        if try db.query("SELECT name FROM sqlite_master WHERE type='table' AND name='papers'").isEmpty {
            try db.exec(Self.schema)
        }
    }

    func snapshot() throws -> JSONValue {
        let decoder = JSONDecoder()
        let papers = try db.query("SELECT id, folder, title, authors, date, arxiv, pdf, rank FROM papers").map { row -> JSONValue in
            var paper = row
            paper["authors"] = .strings((try? decoder.decode([String].self, from: Data(row["authors"].string.utf8))) ?? [])
            let pdf = row["pdf"].string
            paper["pdf_path"] = pdf.isEmpty ? .null : .string(root.appendingPathComponent(pdf).path)
            return paper
        }
        return ["papers": .array(papers), "folders": .array(try db.query("SELECT id, parent, name FROM folders"))]
    }

    func transaction<T>(_ body: (LibraryTx) throws -> T) throws -> T {
        try db.exec("BEGIN IMMEDIATE")
        let tx = LibraryTx(db: db, root: root)
        do {
            let value = try body(tx)
            try db.exec("COMMIT")
            for path in tx.removed { try? FileManager.default.removeItem(at: root.appendingPathComponent(path)) }
            return value
        } catch {
            try? db.exec("ROLLBACK")
            for path in tx.created { try? FileManager.default.removeItem(at: root.appendingPathComponent(path)) }
            throw error
        }
    }
}

final class LibraryTx {
    private let db: SQLiteConnection
    let root: URL
    private(set) var created: [String] = []
    private(set) var removed: [String] = []

    init(db: SQLiteConnection, root: URL) {
        self.db = db
        self.root = root
    }

    @discardableResult
    func all(_ sql: String, _ args: [JSONValue] = []) throws -> [JSONValue] { try db.query(sql, args) }

    func row(_ table: LibraryTable, _ id: String) throws -> [String: JSONValue]? {
        try db.query("SELECT * FROM \(table.rawValue) WHERE id=?", [.string(id)]).first?.object
    }

    func put(_ table: LibraryTable, _ row: [String: JSONValue]) throws {
        let columns = row.keys.sorted()
        let updates = columns.filter { $0 != "id" }.map { "\($0)=excluded.\($0)" }
        let action = updates.isEmpty ? "DO NOTHING" : "DO UPDATE SET " + updates.joined(separator: ",")
        let sql = "INSERT INTO \(table.rawValue)(\(columns.joined(separator: ","))) VALUES("
            + columns.map { _ in "?" }.joined(separator: ",")
            + ") ON CONFLICT(id) \(action)"
        try db.query(sql, columns.map { row[$0] ?? .null })
    }

    func delete(_ table: LibraryTable, _ id: String) throws {
        try db.query("DELETE FROM \(table.rawValue) WHERE id=?", [.string(id)])
    }

    func folders() throws -> [JSONValue] { try all("SELECT * FROM folders") }

    func siblings(_ parent: String) throws -> [String: String] {
        let rows = try all("SELECT id, name FROM folders WHERE parent=?", [.string(parent)])
        return Dictionary(rows.map { ($0["name"].string, $0["id"].string) }, uniquingKeysWith: { first, _ in first })
    }

    func subtree(_ root: String) throws -> Set<String> {
        var children: [String: [String]] = [:]
        for row in try folders() { children[row["parent"].string, default: []].append(row["id"].string) }
        var result: Set<String> = [], queue = [root]
        while let next = queue.popLast() {
            guard result.insert(next).inserted else { continue }
            queue += children[next] ?? []
        }
        return result
    }

    func importPDF(_ source: URL, as id: String) throws -> String {
        let relative = "files/\(id).pdf"
        try FileManager.default.copyItem(at: source, to: root.appendingPathComponent(relative))
        created.append(relative)
        return relative
    }

    func removeFile(_ path: String) { removed.append(path) }
}
