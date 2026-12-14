import Foundation

enum AlbumNaming {
    static func valid(_ name: String) -> Bool {
        !name.isEmpty && name == name.trimmingCharacters(in: .whitespacesAndNewlines)
            && !name.hasPrefix(".") && !name.contains("/") && !name.contains(":") && name.utf8.count <= 255
    }

    static func available(_ name: String, taken: Set<String>) -> String {
        let ext = (name as NSString).pathExtension, stem = (name as NSString).deletingPathExtension
        var n = 2, candidate = name
        while taken.contains(candidate.lowercased()) {
            candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            n += 1
        }
        return candidate
    }
}
