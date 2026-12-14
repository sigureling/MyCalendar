import Foundation
import Observation
import AppKit

enum AlbumFilter: String, CaseIterable {
    case all = "全部", photos = "照片", videos = "视频"

    func admits(_ entry: AlbumEntry) -> Bool {
        switch self {
        case .all: true
        case .photos: entry.isImage
        case .videos: entry.isVideo
        }
    }
}

struct ShotDay: Identifiable {
    let day: Date
    let start: Int
    let items: [AlbumEntry]
    let aspects: [CGFloat]
    var id: Date { day }
}

@MainActor
@Observable
final class AlbumModel {
    let root: URL
    private(set) var library = AlbumLibrary()
    private(set) var folder: URL {
        didSet { shelf = AlbumLibrary.shelf(of: folder, root: root) }
    }
    private(set) var shelf: AlbumShelf?
    private(set) var entries: [AlbumEntry] = []
    private(set) var visible: [AlbumEntry] = []
    private(set) var groupedDays: [ShotDay] = []
    private(set) var cameras: [String] = []
    var selection: Set<URL> = []
    var filter = AlbumFilter.all {
        didSet { rebuildGroups() }
    }
    private(set) var busy: String?
    var error: String?
    private(set) var history: [AlbumChange] = []
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var measureTask: Task<Void, Never>?
    @ObservationIgnored private var cache: [URL: (stamp: Date?, entries: [AlbumEntry])] = [:]
    @ObservationIgnored private var layouts: [Date: (aspects: [CGFloat], width: CGFloat, target: CGFloat, spacing: CGFloat, rows: [JustifiedRow])] = [:]

    init(root: URL) {
        self.root = root
        folder = root
    }

    var title: String { folder == root ? "暗房" : folder.lastPathComponent }

    private func setEntries(_ newEntries: [AlbumEntry]) {
        entries = newEntries
        rebuildGroups()
    }

    private func rebuildGroups() {
        let filtered = filter == .all ? entries : entries.filter(filter.admits)
        var start = 0
        groupedDays = ShotDays.group(filtered, date: { $0.shot }, name: { $0.name }, calendar: .current).map { group in
            defer { start += group.items.count }
            return ShotDay(day: group.day, start: start, items: group.items, aspects: group.items.map { JustifiedRows.clamp($0.aspect) })
        }
        visible = groupedDays.flatMap(\.items)
        selection.formIntersection(visible.map(\.url))
        var seen: [String] = []
        for cam in visible.lazy.compactMap(\.meta?.camera) where !seen.contains(cam) {
            seen.append(cam)
            if seen.count == 3 { break }
        }
        cameras = seen
        layouts.removeAll()
    }

    func rows(for day: ShotDay, width: CGFloat, target: CGFloat, spacing: CGFloat) -> [JustifiedRow] {
        if let cached = layouts[day.day], cached.aspects == day.aspects, cached.width == width, cached.target == target, cached.spacing == spacing {
            return cached.rows
        }
        let layout = JustifiedRows.layout(day.aspects, width: width, target: target, spacing: spacing)
        layouts[day.day] = (aspects: day.aspects, width: width, target: target, spacing: spacing, rows: layout)
        return layout
    }

    func open(_ url: URL) {
        guard AlbumScope.within(url, root: root), url != folder else { return }
        measureTask?.cancel()
        folder = url
        selection = []
        setEntries(cache[url]?.entries ?? [])
        refresh(library: false)
    }

    func refresh(library withLibrary: Bool = true) {
        if withLibrary || folder == root { loadLibrary() }
        guard folder != root else { setEntries([]); return }
        measureTask?.cancel()
        generation += 1
        let current = generation, folder = folder, cached = cache[folder]
        Task {
            let stamp = await Task.detached(priority: .userInitiated) { AlbumFiles.stamp(folder) }.value
            guard current == generation else { return }
            if let cached, stamp != nil, cached.stamp == stamp {
                measure(folder, generation: current)
                return
            }
            let listed = await Task.detached(priority: .userInitiated) { Result { try AlbumFiles.list(folder) } }.value
            guard current == generation else { return }
            switch listed {
            case .success(let list):
                let known = Dictionary((cached?.entries ?? []).map { ($0.url, $0) }, uniquingKeysWith: { a, _ in a })
                let updated = list.map { entry in
                    known[entry.url].flatMap { $0.date == entry.date && $0.measured ? $0 : nil } ?? entry
                }
                setEntries(updated)
                cache[folder] = (stamp, updated)
                measure(folder, generation: current)
            case .failure(let failure):
                setEntries([])
                error = "无法读取“\(folder.lastPathComponent)”：" + failure.localizedDescription
                self.folder = root
                refresh()
            }
        }
    }

    private func loadLibrary() {
        let root = root
        Task {
            let loaded = await Task.detached(priority: .utility) { AlbumFiles.library(root) }.value
            if loaded != library { library = loaded }
            if folder == root, error == nil, let first = (loaded.folders + loaded.series + loaded.videos).first { open(first.url) }
        }
    }

    private func measure(_ folder: URL, generation current: Int) {
        measureTask?.cancel()
        let pending = entries.filter { !$0.measured }
        guard !pending.isEmpty else { return }
        measureTask = Task {
            let done = await Task.detached(priority: .utility) { () -> [AlbumEntry] in
                var results: [AlbumEntry] = []
                results.reserveCapacity(pending.count)
                for entry in pending {
                    if Task.isCancelled { return [] }
                    results.append(AlbumFiles.measured(entry))
                }
                return results
            }.value
            guard !Task.isCancelled, !done.isEmpty, current == generation, self.folder == folder else { return }
            let byURL = Dictionary(done.map { ($0.url, $0) }, uniquingKeysWith: { a, _ in a })
            let updated = entries.map { byURL[$0.url] ?? $0 }
            setEntries(updated)
            cache[folder]?.entries = updated
        }
    }

    func targets(for url: URL) -> [URL] {
        let chosen = selection.contains(url) ? visible.filter { selection.contains($0.url) } : entries.filter { $0.url == url }
        return chosen.filter { !$0.locked }.map(\.url)
    }

    func move(_ urls: [URL], to destination: URL) {
        run(refreshLibrary: false) { AlbumPlanner.move(urls, into: destination, names: AlbumFiles.names) }
    }

    func copy(_ urls: [URL], to destination: URL) {
        guard busy == nil else { return }
        busy = "正在拷贝…"; error = nil
        let root = root
        Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                Result { try AlbumMover.copy(AlbumPlanner.move(urls, into: destination, names: AlbumFiles.names).moves, root: root) }
            }.value
            busy = nil
            if case .failure(let failure) = outcome { error = failure.localizedDescription }
            cache.removeValue(forKey: destination)
            refresh(library: false)
        }
    }

    func create(_ name: String, on shelf: AlbumShelf) {
        let root = root
        run(refreshLibrary: true) {
            guard let plan = AlbumPlanner.shelfItem(name, on: shelf, root: root, names: AlbumFiles.names) else {
                throw AlbumFailure(message: "\(shelf.noun)名称不可用")
            }
            return plan
        }
    }

    var shelfItem: [URL] { shelf == nil ? [] : [folder] }

    var picked: [URL] { visible.filter { selection.contains($0.url) && !$0.locked }.map(\.url) }

    func copyPicked() {
        let urls = visible.filter { selection.contains($0.url) }.map { $0.url as NSURL }
        guard !urls.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls)
    }

    func trash(_ urls: [URL]) {
        let files = urls.filter { AlbumScope.within($0, root: root) }
        guard busy == nil, !files.isEmpty else { return }
        busy = "正在移入废纸篓…"; error = nil
        let trashedFolder = files.contains(folder)
        Task {
            let failures = await Task.detached(priority: .userInitiated) { () -> [String] in
                var failures: [String] = []
                for url in files where FileManager.default.fileExists(atPath: url.path) {
                    do { try AlbumMover.discard(url) }
                    catch { failures.append("“\(url.lastPathComponent)”：\(error.localizedDescription)") }
                }
                return failures
            }.value
            busy = nil
            if let first = failures.first {
                error = failures.count == 1 ? "无法移入废纸篓 \(first)" : "\(failures.count) 个文件无法移入废纸篓，如 \(first)"
            }
            for url in files { cache.removeValue(forKey: url) }
            cache.removeValue(forKey: folder)
            selection.subtract(files)
            if trashedFolder { folder = root }
            refresh(library: trashedFolder)
        }
    }

    func undo() {
        guard busy == nil, let last = history.last else { return }
        busy = "正在撤销…"; error = nil
        let affectsTree = !last.folders.isEmpty
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { Result { try AlbumMover.revert(last) } }.value
            history.removeLast()
            busy = nil
            if case .failure(let failure) = outcome { error = failure.localizedDescription }
            forget(last.moves)
            refresh(library: affectsTree)
        }
    }

    private func run(refreshLibrary: Bool, _ plan: @escaping @Sendable () throws -> AlbumPlan) {
        guard busy == nil else { return }
        busy = "正在整理…"; error = nil
        let root = root
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { () -> Result<AlbumChange?, Error> in
                Result {
                    let next = try plan()
                    return next.isEmpty ? nil : try AlbumMover.apply(next, root: root)
                }
            }.value
            busy = nil
            switch outcome {
            case .success(let change?):
                history.append(change)
                if history.count > 30 { history.removeFirst() }
                forget(change.moves)
                selection = Set(change.moves.map(\.to).filter { $0.deletingLastPathComponent() == folder })
            case .success(nil): break
            case .failure(let failure): error = failure.localizedDescription
            }
            refresh(library: refreshLibrary)
        }
    }

    private func forget(_ moves: [AlbumMove]) {
        for move in moves {
            cache.removeValue(forKey: move.from.deletingLastPathComponent())
            cache.removeValue(forKey: move.to.deletingLastPathComponent())
        }
    }
}
