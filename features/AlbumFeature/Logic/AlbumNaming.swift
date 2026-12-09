import Foundation

enum AlbumNaming {
    static func valid(_ name: String) -> Bool {
        !name.isEmpty && name == name.trimmingCharacters(in: .whitespacesAndNewlines)
            && !name.hasPrefix(".") && !name.contains("/") && !name.contains(":") && name.utf8.count <= 255
    }

    static func available(_ name: String, taken: Set<String>) -> String {
        let lower = Set(taken.map { $0.lowercased() })
        guard lower.contains(name.lowercased()) else { return name }
        let ext = (name as NSString).pathExtension, stem = (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            if !lower.contains(candidate.lowercased()) { return candidate }
            n += 1
        }
    }
}
