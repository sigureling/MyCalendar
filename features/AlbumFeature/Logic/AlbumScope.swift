import Foundation

enum AlbumScope {
    static func components(_ url: URL) -> [String] { url.standardizedFileURL.resolvingSymlinksInPath().pathComponents }

    static func within(_ url: URL, root: URL) -> Bool { components(url).starts(with: components(root)) }
    static func within(_ parts: [String], _ root: [String]) -> Bool { parts.starts(with: root) }

    static func inside(_ parts: [String], _ root: [String]) -> Bool { parts.starts(with: root) && parts.count > root.count }
}
