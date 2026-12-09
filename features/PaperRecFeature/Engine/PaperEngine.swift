import Foundation

enum PaperOperation: Sendable {
    case library
    case create_collection, rename_collection, move_collections, merge_collection
    case trash, file_items, import_arxiv, import_pdfs
}

actor PaperEngine {
    let db: LibraryDB
    let transport: HTTPTransport
    let changed: @Sendable () -> Void
    private var tail: Task<Void, Never>?
    private let lease: Int32

    init(db: LibraryDB, transport: @escaping HTTPTransport = HTTP.live, lease: Int32 = -1, changed: @escaping @Sendable () -> Void = {}) {
        self.db = db; self.transport = transport; self.lease = lease; self.changed = changed
    }

    static func live(module: URL, transport: @escaping HTTPTransport = HTTP.live, changed: @escaping @Sendable () -> Void) throws -> PaperEngine {
        let root = module.appendingPathComponent("library")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let fd = open(root.appendingPathComponent(".lock").path, O_CREAT | O_WRONLY, 0o600)
        guard fd >= 0, flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            if fd >= 0 { close(fd) }
            throw PaperError("engine_locked", "另一个 MyCalendar 正在使用论文库")
        }
        do {
            return PaperEngine(db: try LibraryDB(root: root), transport: transport, lease: fd, changed: changed)
        } catch {
            close(fd)
            throw error
        }
    }

    deinit { if lease >= 0 { close(lease) } }

    func call(_ operation: PaperOperation, _ body: JSONValue = [:]) async throws -> JSONValue {
        if case .library = operation { return try db.snapshot() }
        let previous = tail
        let task = Task {
            await previous?.value
            let result = try await execute(operation, body: body)
            changed()
            return result
        }
        tail = Task { _ = try? await task.value }
        return try await task.value
    }

    private func execute(_ operation: PaperOperation, body: JSONValue) async throws -> JSONValue {
        switch operation {
        case .library:
            return try db.snapshot()
        case .create_collection:
            return try db.transaction { try Ops.createFolder($0, parent: body["parent"].string, name: body["name"].string) }
        case .rename_collection:
            return try db.transaction { try Ops.renameFolder($0, key: body["key"].string, name: body["name"].string) }
        case .move_collections:
            return try db.transaction { try Ops.moveFolders($0, keys: body["keys"].strings, parent: body["parent"].string) }
        case .merge_collection:
            return try db.transaction { try Ops.mergeFolder($0, source: body["source"].string, target: body["target"].string) }
        case .trash:
            return try db.transaction { tx in
                body["resource"].string == "items"
                    ? try Ops.trashPapers(tx, ids: body["keys"].strings)
                    : try Ops.trashFolders(tx, keys: body["keys"].strings)
            }
        case .file_items:
            let add = body["add"].strings, remove = body["remove"].strings
            let filings = body["keys"].strings.map { Filing(key: $0, add: add, remove: remove) }
            return try db.transaction { try Ops.fileItems($0, filings) }
        case .import_pdfs:
            let urls = body["paths"].strings.map { URL(fileURLWithPath: $0) }, add = body["add"].strings
            return try db.transaction { try Ops.importPDFs($0, urls: urls, add: add) }
        case .import_arxiv:
            return try await importArxiv(body)
        }
    }

    private func importArxiv(_ body: JSONValue) async throws -> JSONValue {
        guard let id = ArxivPaper.id(from: body["id"].string) else { throw PaperError("invalid_params", "不是有效的 arXiv 编号") }
        let add = body["add"].strings
        guard !add.isEmpty else { throw PaperError("invalid_params", "请选择要导入的分类") }
        if let existing = try db.paper(arxiv: id) {
            _ = try db.transaction { try Ops.fileItems($0, [Filing(key: existing, add: add)]) }
            return ["key": .string(existing), "existing": true]
        }
        let response = try await Ops.get(transport, HTTP.url("https://export.arxiv.org/api/query", [("id_list", id)]), "arxiv_unreachable", "arXiv")
        guard response.status == 200, let paper = ArxivPaper.parse(response.body) else {
            throw PaperError("arxiv_not_found", "arXiv 上找不到 \(id)")
        }
        return try db.transaction { tx in
            for target in add { _ = try Ops.folder(tx, target) }
            let key = try Ops.insertPaper(tx, paper.fields, folders: add)
            return ["key": .string(key), "existing": false]
        }
    }
}
