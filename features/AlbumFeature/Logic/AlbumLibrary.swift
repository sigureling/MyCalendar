import Foundation

struct AlbumFolder: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    var children: [AlbumFolder]?
    var id: URL { url }
}

enum AlbumShelf: String, CaseIterable, Sendable {
    case series = "摄影集"
    case videos = "视频"

    var title: String { rawValue }
    var noun: String { self == .series ? "摄影集" : "视频项目" }
}

struct AlbumLibrary: Equatable, Sendable {
    var series: [AlbumFolder] = []
    var videos: [AlbumFolder] = []
    var folders: [AlbumFolder] = []

    init(_ top: [AlbumFolder] = []) {
        for folder in top {
            switch AlbumShelf(rawValue: folder.name) {
            case .series?: series = Self.flat(folder.children)
            case .videos?: videos = Self.flat(folder.children)
            case nil: folders.append(folder)
            }
        }
    }

    private static func flat(_ folders: [AlbumFolder]?) -> [AlbumFolder] {
        (folders ?? []).map { AlbumFolder(url: $0.url, name: $0.name) }
    }

    subscript(shelf: AlbumShelf) -> [AlbumFolder] {
        shelf == .series ? series : videos
    }

    static func shelf(of folder: URL, root: URL) -> AlbumShelf? {
        let parts = AlbumScope.components(folder).dropFirst(AlbumScope.components(root).count)
        return parts.count == 2 ? parts.first.flatMap(AlbumShelf.init(rawValue:)) : nil
    }
}
