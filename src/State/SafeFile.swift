import Foundation

enum SafeFile {

    static func writeAtomic(_ bytes: Data, to url: URL) throws {
        let tmp = url.appendingPathExtension("tmp")
        do {
            try bytes.write(to: tmp)
            try sync(tmp.path, flags: O_WRONLY)
            guard rename(tmp.path, url.path) == 0 else { throw posixError() }
        } catch {
            try? FileManager.default.removeItem(at: tmp)
            throw error
        }
        try? sync(url.deletingLastPathComponent().path, flags: O_RDONLY)
    }

    private static func sync(_ path: String, flags: Int32) throws {
        let fd = open(path, flags)
        guard fd >= 0 else { throw posixError() }
        defer { close(fd) }
        guard fsync(fd) == 0 else { throw posixError() }
    }

    private static func posixError() -> NSError { NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }

    @discardableResult
    static func quarantine(_ bytes: Data, in folder: URL, reason: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(reason)-\(stamp())-\(UUID()).json")
        try bytes.write(to: url, options: .withoutOverwriting)
        try sync(url.path, flags: O_WRONLY)
        guard try Data(contentsOf: url) == bytes else { throw CocoaError(.fileReadCorruptFile) }
        try? sync(folder.path, flags: O_RDONLY)
        return url
    }

    static func snapshotNames(in folder: URL) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let daily = /mycalendar-\d{4}-\d{2}-\d{2}\.json/
        return names.filter { $0.wholeMatch(of: daily) != nil }.sorted(by: >)
    }

    @discardableResult
    static func saveDailySnapshot(source: URL, folder: URL, dayKey: String, keep: Int = 30, beforeCopy: () -> Bool = { true }) -> String? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: source.path) else { return nil }
        let name = "mycalendar-\(dayKey).json"
        let dest = folder.appendingPathComponent(name)
        guard !fm.fileExists(atPath: dest.path) else { return nil }

        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        guard beforeCopy() else { return nil }
        guard let bytes = try? Data(contentsOf: source), (try? writeAtomic(bytes, to: dest)) != nil else { return nil }
        for old in snapshotNames(in: folder).dropFirst(keep) {
            try? fm.removeItem(at: folder.appendingPathComponent(old))
        }
        return name
    }

    static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss-SSS"
        return formatter.string(from: Date())
    }
}
