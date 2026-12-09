import Foundation
import SQLite3

final class SQLiteConnection {
    private var handle: OpaquePointer?
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(path: String) throws {
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "open failed"
            sqlite3_close(handle); throw PaperError("sqlite_open_failed", message)
        }
        sqlite3_busy_timeout(handle, 10_000)
        try exec("PRAGMA foreign_keys=ON")
        try exec("PRAGMA journal_mode=WAL")
        try exec("PRAGMA synchronous=NORMAL")
    }
    deinit { sqlite3_close(handle) }

    func exec(_ sql: String) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw failure() }
    }

    @discardableResult
    func query(_ sql: String, _ args: [JSONValue] = []) throws -> [JSONValue] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        for (index, value) in args.enumerated() {
            let i = Int32(index + 1)
            switch value {
            case .null: sqlite3_bind_null(statement, i)
            case .bool(let b): sqlite3_bind_int64(statement, i, b ? 1 : 0)
            case .number(let n):
                if n == n.rounded(), abs(n) < 9e15 { sqlite3_bind_int64(statement, i, Int64(n)) }
                else { sqlite3_bind_double(statement, i, n) }
            case .string(let s): sqlite3_bind_text(statement, i, s, -1, Self.transient)
            case .array, .object: sqlite3_bind_text(statement, i, value.json, -1, Self.transient)
            }
        }
        var rows: [JSONValue] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE { return rows }
            guard code == SQLITE_ROW else { throw failure() }
            var row: [String: JSONValue] = [:]
            for c in 0..<sqlite3_column_count(statement) {
                let name = String(cString: sqlite3_column_name(statement, c))
                switch sqlite3_column_type(statement, c) {
                case SQLITE_INTEGER: row[name] = .number(Double(sqlite3_column_int64(statement, c)))
                case SQLITE_FLOAT: row[name] = .number(sqlite3_column_double(statement, c))
                case SQLITE_NULL: row[name] = .null
                default: row[name] = .string(String(cString: sqlite3_column_text(statement, c)))
                }
            }
            rows.append(.object(row))
        }
    }

    private func failure() -> PaperError {
        let message = String(cString: sqlite3_errmsg(handle))
        return PaperError(sqlite3_errcode(handle) == SQLITE_CONSTRAINT ? "constraint" : "sqlite_error", message)
    }
}

struct PaperError: LocalizedError, Equatable {
    let code: String
    let message: String
    init(_ code: String, _ message: String? = nil) { self.code = code; self.message = message ?? code }
    var errorDescription: String? { message }
    static func == (a: PaperError, b: PaperError) -> Bool { a.code == b.code }
}
