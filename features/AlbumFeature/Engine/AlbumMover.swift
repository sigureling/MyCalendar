import Foundation

struct AlbumChange: Sendable {
    let label: String
    let folders: [URL]
    let moves: [AlbumMove]
}

enum AlbumMover {
    static func apply(_ plan: AlbumPlan, root: URL) throws -> AlbumChange {
        let fm = FileManager.default
        try check(plan.moves, root: root)
        let base = AlbumScope.components(root)
        for folder in plan.folders where !AlbumScope.inside(AlbumScope.components(folder), base) {
            throw AlbumFailure(message: "只能在图片文件夹里新建文件夹")
        }
        var made: [URL] = [], done: [AlbumMove] = []
        do {
            for folder in plan.folders {
                try fm.createDirectory(at: folder, withIntermediateDirectories: false)
                made.append(folder)
            }
            for move in plan.moves {
                guard !exists(move.to) else { throw AlbumFailure(message: "“\(move.to.lastPathComponent)”已存在，未覆盖") }
                try fm.moveItem(at: move.from, to: move.to)
                done.append(move)
            }
        } catch {
            _ = restore(done, made)
            throw error
        }
        return AlbumChange(label: plan.label, folders: made, moves: done)
    }

    static func copy(_ copies: [AlbumMove], root: URL) throws -> [URL] {
        try check(copies, root: root)
        var made: [URL] = []
        do {
            for item in copies {
                guard !exists(item.to) else { throw AlbumFailure(message: "“\(item.to.lastPathComponent)”已存在，未覆盖") }
                try FileManager.default.copyItem(at: item.from, to: item.to)
                made.append(item.to)
            }
        } catch {
            for url in made.reversed() { try? discard(url) }
            throw error
        }
        return made
    }

    static func discard(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    static func revert(_ change: AlbumChange) throws {
        let skipped = restore(change.moves, change.folders)
        if skipped > 0 { throw AlbumFailure(message: "有 \(skipped) 项已在别处改动，保持原样未撤销") }
    }

    private static func check(_ moves: [AlbumMove], root: URL) throws {
        let base = AlbumScope.components(root)
        for move in moves {
            guard AlbumScope.inside(AlbumScope.components(move.from), base),
                  AlbumScope.within(AlbumScope.components(move.to.deletingLastPathComponent()), base) else {
                throw AlbumFailure(message: "只能整理图片文件夹里的内容")
            }
            if (try? move.from.resourceValues(forKeys: [.isPackageKey]))?.isPackage == true {
                throw AlbumFailure(message: "“\(move.from.lastPathComponent)”是应用资料库，不能整理")
            }
        }
    }

    private static func restore(_ moves: [AlbumMove], _ folders: [URL]) -> Int {
        var skipped = 0
        for move in moves.reversed() {
            guard exists(move.to), !exists(move.from),
                  (try? FileManager.default.moveItem(at: move.to, to: move.from)) != nil else { skipped += 1; continue }
        }
        for folder in folders.reversed() where rmdir(folder.path) != 0 { skipped += 1 }
        return skipped
    }

    private static func exists(_ url: URL) -> Bool { (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil }
}
