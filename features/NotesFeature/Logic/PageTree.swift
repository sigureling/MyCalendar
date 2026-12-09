import Foundation

public struct PageTree: Equatable, Sendable {
    public private(set) var children: [String: [String]] = [:]

    public init(files: [String], order: [String: [String]]) {
        for file in files where file.hasSuffix(".md") {
            let path = String(file.dropLast(3))
            children[Self.parent(path), default: []].append(path)
        }
        for (parent, paths) in children {
            let ranked = order[parent] ?? []
            children[parent] = paths.sorted { a, b in
                let ia = ranked.firstIndex(of: Self.name(a)) ?? Int.max, ib = ranked.firstIndex(of: Self.name(b)) ?? Int.max
                return ia != ib ? ia < ib : Self.name(a).localizedStandardCompare(Self.name(b)) == .orderedAscending
            }
        }
    }

    public var order: [String: [String]] { children.mapValues { $0.map(Self.name) } }

    public func kids(_ path: String) -> [String] { children[path] ?? [] }

    public struct Row: Hashable, Sendable {
        public let path: String
        public let depth: Int
        public let hasChildren: Bool
    }

    public func rows(expanded: Set<String>) -> [Row] {
        func walk(_ parent: String, _ depth: Int) -> [Row] {
            kids(parent).flatMap { path in
                [Row(path: path, depth: depth, hasChildren: !kids(path).isEmpty)] + (expanded.contains(path) ? walk(path, depth + 1) : [])
            }
        }
        return walk("", 0)
    }

    public func contains(_ path: String) -> Bool { kids(Self.parent(path)).contains(path) }

    public static func parent(_ path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: "/")
    }

    public static func name(_ path: String) -> String { String(path.split(separator: "/").last ?? "") }

    public static func join(_ parent: String, _ name: String) -> String { parent.isEmpty ? name : parent + "/" + name }

    public static func sanitize(_ title: String) -> String {
        let cleaned = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "(", with: "（").replacingOccurrences(of: ")", with: "）")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return cleaned.isEmpty ? "无标题" : String(cleaned.prefix(120))
    }

    public static func unique(_ name: String, among taken: [String]) -> String {
        let lower = Set(taken.map { $0.lowercased() })
        guard lower.contains(name.lowercased()) else { return name }
        return (2...).lazy.map { "\(name) \($0)" }.first { !lower.contains($0.lowercased()) }!
    }

    public static func isInside(_ path: String, _ ancestor: String) -> Bool {
        path == ancestor || path.hasPrefix(ancestor + "/")
    }
}

public enum PageLinks {
    public static func retarget(_ markdown: String, file oldFile: String, to newFile: String, moving from: String, to destination: String) -> String {
        let oldDir = PageTree.parent(oldFile), newDir = PageTree.parent(newFile)
        return markdown.replacing(/\]\(((?![a-zA-Z]+:)[^)#\/][^)]*)\)/) { match in
            var target = resolve(String(match.1), in: oldDir)
            if PageTree.isInside(target, from) || target == from + ".md" { target = destination + target.dropFirst(from.count) }
            return "](\(relative(target, from: newDir)))"
        }
    }

    public static func resolve(_ link: String, in dir: String) -> String {
        var parts = dir.split(separator: "/").map(String.init)
        for part in link.split(separator: "/") {
            if part == ".." { _ = parts.popLast() } else if part != "." { parts.append(String(part)) }
        }
        return parts.joined(separator: "/")
    }

    public static func relative(_ target: String, from dir: String) -> String {
        let a = dir.split(separator: "/"), b = target.split(separator: "/")
        let common = zip(a, b).prefix { $0 == $1 }.count
        return (Array(repeating: "..", count: a.count - common) + b.dropFirst(common).map(String.init)).joined(separator: "/")
    }
}
