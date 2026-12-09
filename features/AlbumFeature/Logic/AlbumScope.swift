import Foundation

enum AlbumScope {
    static func components(_ url: URL) -> [String] { url.standardizedFileURL.resolvingSymlinksInPath().pathComponents }

    static func within(_ url: URL, root: URL) -> Bool { components(url).starts(with: components(root)) }

    static func inside(_ url: URL, root: URL) -> Bool {
        let (deep, shallow) = (components(url), components(root))
        return deep.starts(with: shallow) && deep.count > shallow.count
    }
}
