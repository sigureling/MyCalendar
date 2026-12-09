import AppKit
import Observation

@MainActor
@Observable
public final class NoteStore {
    public let root: URL
    public private(set) var tree = PageTree(files: [], order: [:])
    public var message: String?
    @ObservationIgnored private let fm = FileManager.default

    public static func directory(root: URL) -> URL { root.appendingPathComponent("modules/Notes", isDirectory: true) }

    public init(root: URL) {
        self.root = root
        reload()
    }

    var pages: URL { root.appendingPathComponent("pages", isDirectory: true) }
    private var orderFile: URL { root.appendingPathComponent("order.json") }

    public func url(of path: String) -> URL { pages.appendingPathComponent(path + ".md") }

    private func folder(of path: String) -> URL { path.isEmpty ? pages : pages.appendingPathComponent(path, isDirectory: true) }

    func reload(order: [String: [String]]? = nil) {
        let saved = order ?? ((try? Data(contentsOf: orderFile)).flatMap { try? JSONDecoder().decode([String: [String]].self, from: $0) } ?? [:])
        let files = (fm.enumerator(atPath: pages.path)?.allObjects as? [String]) ?? []
        tree = PageTree(files: files.filter { $0.hasSuffix(".md") && !$0.split(separator: "/").contains { $0.hasPrefix(".") } }, order: saved)
        if order != nil {
            let compact = tree.order.filter { $0.value.count > 1 }
            attempt {
                if compact.isEmpty { try? fm.removeItem(at: orderFile) }
                else { try JSONEncoder.notes.encode(compact).write(to: orderFile, options: .atomic) }
            }
        }
    }

    public func load(_ path: String) -> [Block] {
        (try? String(contentsOf: url(of: path), encoding: .utf8)).map(Markdown.parse) ?? []
    }

    public func save(_ blocks: [Block], to path: String) {
        guard tree.contains(path) else { return }
        attempt { try Markdown.serialize(blocks).write(to: url(of: path), atomically: true, encoding: .utf8) }
    }

    @discardableResult
    public func create(in parent: String, title: String = "无标题") -> String? {
        let name = PageTree.unique(PageTree.sanitize(title), among: tree.kids(parent).map(PageTree.name))
        let path = PageTree.join(parent, name)
        var order = tree.order
        order[parent, default: []].append(name)
        return attempt {
            try fm.createDirectory(at: folder(of: parent), withIntermediateDirectories: true)
            try Data().write(to: url(of: path), options: .withoutOverwriting)
            reload(order: order)
            return path
        }
    }

    @discardableResult
    public func rename(_ path: String, to title: String) -> String {
        let parent = PageTree.parent(path)
        let others = tree.kids(parent).filter { $0 != path }.map(PageTree.name)
        let name = PageTree.unique(PageTree.sanitize(title), among: others)
        guard name != PageTree.name(path) else { return path }
        let index = tree.kids(parent).firstIndex(of: path) ?? 0
        return relocate(path, to: PageTree.join(parent, name), at: index) ?? path
    }

    @discardableResult
    public func move(_ path: String, into parent: String, before sibling: String? = nil) -> String? {
        guard !PageTree.isInside(parent, path) else { return nil }
        let staying = tree.kids(parent).filter { $0 != path }
        let index = sibling.flatMap { staying.firstIndex(of: $0) } ?? staying.count
        let name = PageTree.parent(path) == parent ? PageTree.name(path) : PageTree.unique(PageTree.name(path), among: staying.map(PageTree.name))
        return relocate(path, to: PageTree.join(parent, name), at: index)
    }

    private func relocate(_ from: String, to destination: String, at index: Int) -> String? {
        var order = tree.order
        let oldParent = PageTree.parent(from), newParent = PageTree.parent(destination)
        order[oldParent]?.removeAll { $0 == PageTree.name(from) }
        var siblings = (order[newParent] ?? []).filter { $0 != PageTree.name(destination) }
        siblings.insert(PageTree.name(destination), at: min(index, siblings.count))
        order[newParent] = siblings
        if let kids = order.removeValue(forKey: from) { order[destination] = kids }
        for key in order.keys where key.hasPrefix(from + "/") { order[destination + key.dropFirst(from.count)] = order.removeValue(forKey: key) }
        guard from != destination else { reload(order: order); return destination }
        let all = tree.children.values.flatMap { $0 }
        return attempt {
            try fm.createDirectory(at: folder(of: newParent), withIntermediateDirectories: true)
            try fm.moveItem(at: url(of: from), to: url(of: destination))
            if fm.fileExists(atPath: folder(of: from).path) { try fm.moveItem(at: folder(of: from), to: folder(of: destination)) }
            removeIfEmpty(folder(of: oldParent))
            for old in all {
                let new = PageTree.isInside(old, from) ? destination + old.dropFirst(from.count) : old
                guard let text = try? String(contentsOf: url(of: new), encoding: .utf8) else { continue }
                let fixed = PageLinks.retarget(text, file: "pages/\(old).md", to: "pages/\(new).md", moving: "pages/\(from)", to: "pages/\(destination)")
                if fixed != text { try fixed.write(to: url(of: new), atomically: true, encoding: .utf8) }
            }
            reload(order: order)
            return destination
        }
    }

    public func delete(_ path: String) {
        let parent = PageTree.parent(path)
        var order = tree.order
        order[parent]?.removeAll { $0 == PageTree.name(path) }
        attempt {
            try fm.trashItem(at: url(of: path), resultingItemURL: nil)
            if fm.fileExists(atPath: folder(of: path).path) { try fm.trashItem(at: folder(of: path), resultingItemURL: nil) }
            removeIfEmpty(folder(of: parent))
            if !parent.isEmpty, let text = try? String(contentsOf: url(of: parent), encoding: .utf8) {
                let link = "](\(PageLinks.relative("pages/\(path).md", from: "pages/" + PageTree.parent(parent))))"
                let lines = text.components(separatedBy: "\n")
                let kept = lines.filter { !($0.trimmingCharacters(in: .whitespaces).hasPrefix("[") && $0.hasSuffix(link)) }
                if kept.count != lines.count {
                    try kept.joined(separator: "\n").write(to: url(of: parent), atomically: true, encoding: .utf8)
                }
            }
            reload(order: order)
        }
    }

    public func importAsset(_ source: URL, for page: String) -> String? {
        asset(source.pathExtension.isEmpty ? "png" : source.pathExtension.lowercased(), for: page) { try fm.copyItem(at: source, to: $0) }
    }

    public func importAsset(png data: Data, for page: String) -> String? {
        asset("png", for: page) { try data.write(to: $0, options: .atomic) }
    }

    private func asset(_ ext: String, for page: String, _ write: (URL) throws -> Void) -> String? {
        let assets = root.appendingPathComponent("assets", isDirectory: true)
        let name = UUID().uuidString.lowercased() + "." + ext
        return attempt {
            try fm.createDirectory(at: assets, withIntermediateDirectories: true)
            try write(assets.appendingPathComponent(name))
            return PageLinks.relative("assets/" + name, from: "pages/" + PageTree.parent(page))
        }
    }

    public func resolve(_ link: String, from page: String) -> URL {
        root.appendingPathComponent(PageLinks.resolve(link, in: "pages/" + PageTree.parent(page)))
    }

    public func page(at link: String, from page: String) -> String? {
        let target = PageLinks.resolve(link, in: "pages/" + PageTree.parent(page))
        guard target.hasPrefix("pages/"), target.hasSuffix(".md") else { return nil }
        let path = String(target.dropFirst(6).dropLast(3))
        return tree.contains(path) ? path : nil
    }

    public func link(to child: String, from page: String) -> String {
        PageLinks.relative("pages/\(child).md", from: "pages/" + PageTree.parent(page))
    }

    private func removeIfEmpty(_ dir: URL) {
        guard dir != pages, (try? fm.contentsOfDirectory(atPath: dir.path))?.isEmpty == true else { return }
        try? fm.removeItem(at: dir)
    }

    @discardableResult
    private func attempt<T>(_ body: () throws -> T) -> T? {
        do { return try body() } catch {
            message = "笔记保存失败：\(error.localizedDescription)"
            return nil
        }
    }
}

extension JSONEncoder {
    static let notes: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return e
    }()
}
