import Foundation
@testable import PaperRecFeature

enum EngineFixtures {
    static func module() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("paperrec-test-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    static func engine(_ root: URL, events: Recorded? = nil, transport: @escaping HTTPTransport = { _ in throw URLError(.notConnectedToInternet) }) throws -> PaperEngine {
        PaperEngine(db: try LibraryDB(root: root), transport: transport, changed: { events?.add("changed") })
    }

    static func folder(_ db: LibraryDB, _ name: String, parent: String = "") throws -> String {
        try db.transaction { try Ops.createFolder($0, parent: parent, name: name) }["key"].string
    }

    static func paper(_ db: LibraryDB, _ title: String, in folder: String, pdf: URL? = nil) throws -> String {
        try db.transaction { try Ops.insertPaper($0, ["title": .string(title), "date": "2026-10-01"], folder: folder, pdf: pdf) }
    }

    static func pdf(_ root: URL, _ name: String = "source.pdf") throws -> URL {
        let url = root.appendingPathComponent(name)
        try Data("%PDF".utf8).write(to: url)
        return url
    }

    static func library(_ db: LibraryDB) throws -> Library { Library(try db.snapshot()) }

    static func folderRow(_ id: String, _ name: String, _ parent: String = "") -> JSONValue {
        ["id": .string(id), "name": .string(name), "parent": .string(parent)]
    }

    static func paperRow(_ id: String, _ title: String, date: String = "", in folder: String = "", pdf: Bool = false) -> JSONValue {
        ["id": .string(id), "title": .string(title), "authors": .strings([]), "date": .string(date),
         "added": "2026-10-01T00:00:00Z", "folder": .string(folder), "pdf_path": pdf ? .string("/tmp/\(id).pdf") : .null]
    }
}

final class Recorded: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [String] = []
    func add(_ value: String) { lock.withLock { items.append(value) } }
    var all: [String] { lock.withLock { items } }
}
