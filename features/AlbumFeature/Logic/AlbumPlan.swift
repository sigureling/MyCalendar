import Foundation

struct AlbumMove: Equatable, Sendable {
    let from: URL
    let to: URL
}

struct AlbumPlan: Equatable, Sendable {
    var label: String
    var folders: [URL] = []
    var moves: [AlbumMove] = []
    var isEmpty: Bool { folders.isEmpty && moves.isEmpty }
}

enum AlbumPlanner {
    static func move(_ sources: [URL], into folder: URL, names: (URL) -> Set<String>) -> AlbumPlan {
        var taken = names(folder)
        let target = AlbumScope.components(folder)
        var plan = AlbumPlan(label: "")
        for source in sources {
            let own = AlbumScope.components(source)
            guard Array(own.dropLast()) != target, !target.starts(with: own) else { continue }
            let name = AlbumNaming.available(source.lastPathComponent, taken: taken)
            taken.insert(name)
            plan.moves.append(AlbumMove(from: source, to: folder.appendingPathComponent(name)))
        }
        plan.label = "移动 \(plan.moves.count) 项到“\(folder.lastPathComponent)”"
        return plan
    }

    static func shelfItem(_ name: String, on shelf: AlbumShelf, root: URL, names: (URL) -> Set<String>) -> AlbumPlan? {
        guard AlbumNaming.valid(name) else { return nil }
        let parent = root.appendingPathComponent(shelf.rawValue)
        let folder = parent.appendingPathComponent(AlbumNaming.available(name, taken: names(parent)))
        var plan = AlbumPlan(label: "新建\(shelf.noun)“\(folder.lastPathComponent)”", folders: [folder])
        if !names(root).contains(shelf.rawValue) { plan.folders.insert(parent, at: 0) }
        return plan
    }
}
