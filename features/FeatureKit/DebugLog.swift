import Foundation

public enum DebugLog {
    private static let fileURL = ProcessInfo.processInfo.environment["MYCAL_DEBUG_LOG"].map { URL(fileURLWithPath: $0) }

    public static func log(_ message: String) {
        NSLog("MyCalendar: %@", message)
        guard let url = fileURL else { return }
        let line = "[\(Date().ISO8601Format())] \(message)\n"
        if let handle = try? FileHandle(forWritingTo: url), (try? handle.seekToEnd()) != nil {
            try? handle.write(contentsOf: Data(line.utf8))
            try? handle.close()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
