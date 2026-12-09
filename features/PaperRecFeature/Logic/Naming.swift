enum Naming {
    static func leaf(_ path: String) -> String { segments(path).last ?? path }

    static func segments(_ path: String) -> [String] {
        path.split(separator: "/").map { part in
            let name = part.replacing(/^\d+[_\s.-]+/, with: "")
            return name.isEmpty ? String(part) : String(name)
        }
    }

    static func trail(_ path: String) -> String { segments(path).joined(separator: " › ") }

    static func tint(_ path: String, slots: Int) -> Int {
        let branch = segments(path).first ?? path
        return Int(branch.unicodeScalars.reduce(UInt32(0)) { $0 &* 31 &+ $1.value } % UInt32(max(1, slots)))
    }
}
