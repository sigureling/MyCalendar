import Foundation
import CryptoKit

func newID() -> String { UUID().uuidString.lowercased() }

enum LibraryTable: String {
    case papers, folders, memberships

    var key: [String] { self == .memberships ? ["paper", "folder"] : ["id"] }
}

enum FileChange {
    case moved(from: String, to: String)
    case created(String)
}

final class LibraryDB {
    static let schemaVersion = 5
    static let schema = """
    CREATE TABLE schema_version(version INTEGER PRIMARY KEY);
    CREATE TABLE papers(id TEXT PRIMARY KEY, title TEXT NOT NULL, authors TEXT NOT NULL, date TEXT NOT NULL DEFAULT '',
        arxiv TEXT UNIQUE, pdf TEXT, added TEXT NOT NULL);
    CREATE TABLE folders(id TEXT PRIMARY KEY, parent TEXT NOT NULL DEFAULT '', name TEXT NOT NULL, UNIQUE(parent, name));
    CREATE TABLE memberships(paper TEXT NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
        folder TEXT NOT NULL REFERENCES folders(id) ON DELETE CASCADE, PRIMARY KEY(paper, folder));
    CREATE INDEX idx_memberships_folder ON memberships(folder);
    CREATE INDEX idx_papers_pdf ON papers(pdf) WHERE pdf IS NOT NULL;
    INSERT INTO schema_version VALUES(\(schemaVersion));
    """

    let root: URL
    private let db: SQLiteConnection

    init(root: URL) throws {
        self.root = root
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("files"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("trash"), withIntermediateDirectories: true)
        db = try SQLiteConnection(path: root.appendingPathComponent("library.sqlite").path)
        let existing = try db.query("SELECT name FROM sqlite_master WHERE type='table' AND name='schema_version'")
        if existing.isEmpty {
            try db.exec(Self.schema)
        } else {
            let version = try db.query("SELECT version FROM schema_version").first?["version"].int ?? 0
            guard version == Self.schemaVersion else {
                throw PaperError("library_schema_mismatch", "文献库版本 \(version) 与应用的 \(Self.schemaVersion) 不符，已停止打开")
            }
        }
    }

    func snapshot() throws -> JSONValue {
        let links = try db.query("SELECT paper, folder FROM memberships")
        var filed: [String: [JSONValue]] = [:]
        for link in links { filed[link["paper"].string, default: []].append(link["folder"]) }
        let papers = try db.query("SELECT * FROM papers ORDER BY date DESC, title").map { row -> JSONValue in
            var paper = row
            paper["authors"] = (try? JSONValue(parsing: row["authors"].string)) ?? .array([])
            paper["collections"] = .array(filed[row["id"].string] ?? [])
            let pdf = row["pdf"].string
            paper["pdf_path"] = pdf.isEmpty ? .null : .string(root.appendingPathComponent(pdf).path)
            return paper
        }
        return ["papers": .array(papers), "folders": .array(try db.query("SELECT * FROM folders"))]
    }

    func paper(arxiv: String) throws -> String? {
        try db.query("SELECT id FROM papers WHERE arxiv=?", [.string(arxiv)]).first?["id"].string
    }

    func transaction<T>(_ body: (LibraryTx) throws -> T) throws -> T {
        try db.exec("BEGIN IMMEDIATE")
        let tx = LibraryTx(db: db, root: root)
        do {
            let value = try body(tx)
            try db.exec("COMMIT")
            return value
        } catch {
            try? db.exec("ROLLBACK")
            tx.revertFiles()
            throw error
        }
    }
}

final class LibraryTx {
    private let db: SQLiteConnection
    let root: URL
    private(set) var files: [FileChange] = []

    init(db: SQLiteConnection, root: URL) {
        self.db = db
        self.root = root
    }

    func all(_ sql: String, _ args: [JSONValue] = []) throws -> [JSONValue] { try db.query(sql, args) }

    func row(_ table: LibraryTable, _ key: [String: JSONValue]) throws -> [String: JSONValue]? {
        try db.query("SELECT * FROM \(table.rawValue) WHERE " + Self.clause(table), table.key.map { key[$0] ?? .null }).first?.object
    }

    func put(_ table: LibraryTable, _ row: [String: JSONValue]) throws {
        let columns = row.keys.sorted()
        let updates = columns.filter { !table.key.contains($0) }.map { "\($0)=excluded.\($0)" }
        let action = updates.isEmpty ? "DO NOTHING" : "DO UPDATE SET " + updates.joined(separator: ",")
        let sql = "INSERT INTO \(table.rawValue)(\(columns.joined(separator: ","))) VALUES("
            + columns.map { _ in "?" }.joined(separator: ",")
            + ") ON CONFLICT(\(table.key.joined(separator: ","))) \(action)"
        try db.query(sql, columns.map { row[$0] ?? .null })
    }

    func delete(_ table: LibraryTable, _ key: [String: JSONValue]) throws {
        try db.query("DELETE FROM \(table.rawValue) WHERE " + Self.clause(table), table.key.map { key[$0] ?? .null })
    }

    func folders() throws -> [JSONValue] { try all("SELECT * FROM folders") }

    func siblings(_ parent: String) throws -> [String: String] {
        let rows = try all("SELECT id, name FROM folders WHERE parent=?", [.string(parent)])
        return Dictionary(rows.map { ($0["name"].string, $0["id"].string) }, uniquingKeysWith: { first, _ in first })
    }

    func subtree(_ root: String) throws -> Set<String> {
        let folders = try folders()
        var result: Set<String> = [], queue = [root]
        while let next = queue.popLast() {
            guard result.insert(next).inserted else { continue }
            queue += folders.filter { $0["parent"].string == next }.map { $0["id"].string }
        }
        return result
    }

    func paper(pdf: String) throws -> String? {
        try all("SELECT id FROM papers WHERE pdf=?", [.string(pdf)]).first?["id"].string
    }

    func importPDF(_ source: URL) throws -> String {
        let digest = try Self.md5(source)
        let relative = "files/\(digest).pdf"
        let target = root.appendingPathComponent(relative)
        if !FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.copyItem(at: source, to: target)
            files.append(.created(relative))
        }
        return relative
    }

    func moveFile(_ from: String, to: String) throws {
        let source = root.appendingPathComponent(from), target = root.appendingPathComponent(to)
        guard FileManager.default.fileExists(atPath: source.path) else { return }
        try FileManager.default.moveItem(at: source, to: target)
        files.append(.moved(from: from, to: to))
    }

    func revertFiles() {
        let fm = FileManager.default
        for change in files.reversed() {
            switch change {
            case .moved(let from, let to):
                let current = root.appendingPathComponent(to)
                if fm.fileExists(atPath: current.path) {
                    try? fm.moveItem(at: current, to: root.appendingPathComponent(from))
                }
            case .created(let path):
                try? fm.removeItem(at: root.appendingPathComponent(path))
            }
        }
        files = []
    }

    private static func clause(_ table: LibraryTable) -> String {
        table.key.map { "\($0)=?" }.joined(separator: " AND ")
    }

    private static func md5(_ url: URL) throws -> String {
        Insecure.MD5.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }
}
