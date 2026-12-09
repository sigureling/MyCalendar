import Foundation

public enum CorruptFile {
    public static func quarantine(_ url: URL) throws -> URL {
        let stamp = Int(Date().timeIntervalSince1970)
        let aside = url.deletingPathExtension().appendingPathExtension("corrupt-\(stamp).json")
        try FileManager.default.moveItem(at: url, to: aside)
        return aside
    }
}
