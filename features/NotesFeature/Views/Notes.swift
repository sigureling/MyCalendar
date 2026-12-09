import Foundation
import Observation
import FeatureKit

@MainActor
@Observable
public final class Notes {
    public let store: NoteStore
    public var expanded: Set<String> = []
    public var renaming: String?
    @ObservationIgnored public var newlyCreated: String?
    @ObservationIgnored var lastRename: (from: String, to: String)?
    @ObservationIgnored private var pending: (path: String, blocks: () -> [Block])?
    @ObservationIgnored private let timer = OneShotTimer()

    public init(directory: URL) { store = NoteStore(root: directory) }

    func edited(_ path: String, _ blocks: @escaping () -> [Block]) {
        pending = (path, blocks)
        timer.schedule(at: Date().addingTimeInterval(0.5)) { [weak self] in self?.flush() }
    }

    public func flush() {
        timer.cancel()
        guard let pending else { return }
        self.pending = nil
        store.save(pending.blocks(), to: pending.path)
    }

    public func create(in parent: String) -> String? {
        flush()
        if !parent.isEmpty { expanded.insert(parent) }
        let created = store.create(in: parent)
        newlyCreated = created
        return created
    }

    public func rename(_ path: String, to title: String) -> String {
        flush()
        let renamed = remap(path, store.rename(path, to: title))
        if renamed != path { lastRename = (path, renamed) }
        return renamed
    }

    public func move(_ path: String, into parent: String, before sibling: String? = nil) -> String? {
        flush()
        guard let moved = store.move(path, into: parent, before: sibling) else { return nil }
        if !parent.isEmpty { expanded.insert(parent) }
        return remap(path, moved)
    }

    public func delete(_ path: String) {
        flush()
        store.delete(path)
        expanded = expanded.filter { !PageTree.isInside($0, path) }
    }

    private func remap(_ old: String, _ new: String) -> String {
        expanded = Set(expanded.map { PageTree.isInside($0, old) ? new + $0.dropFirst(old.count) : $0 })
        return new
    }

    public func reveal(_ path: String) {
        var parent = PageTree.parent(path)
        while !parent.isEmpty { expanded.insert(parent); parent = PageTree.parent(parent) }
    }
}
