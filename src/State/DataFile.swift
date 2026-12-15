import FeatureKit
import Foundation

@MainActor
struct DataFile {
    let root: URL
    var fileURL: URL { root.appendingPathComponent("data/mycalendar.json") }
    var backupFolderURL: URL { root.appendingPathComponent("backups") }

    static func locateRoot() -> URL {
        let bundle = Bundle.main.bundleURL
        guard bundle.pathExtension == "app" else {
            return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        }
        return root(forBundleURL: bundle)
    }

    static func root(forBundleURL url: URL) -> URL {
        let bundle = url.resolvingSymlinksInPath()
        let parent = bundle.deletingLastPathComponent()
        let contents = parent.deletingLastPathComponent()
        if parent.lastPathComponent == "Applications", contents.lastPathComponent == "Contents" {
            return contents.deletingLastPathComponent().deletingLastPathComponent()
        }
        return parent
    }

    struct LoadResult {
        enum Outcome: Equatable {
            case loaded
            case firstRun
            case recovered(snapshot: String, wasCorrupt: Bool)
            case corrupt
            case unreadable
        }

        var data: CalendarData
        var bytes: Data?
        var outcome: Outcome

        var needsSave: Bool {
            switch outcome {
            case .firstRun, .recovered: true
            default: false
            }
        }
    }

    func load(readOnly: Bool = false) -> LoadResult {
        guard let bytes = try? Data(contentsOf: fileURL) else {
            guard !FileManager.default.fileExists(atPath: fileURL.path) else {
                DebugLog.log("数据文件存在但无法读取：保留原文件，不自动恢复或覆盖")
                return LoadResult(data: CalendarData(), outcome: .unreadable)
            }
            if let recovered = restoreFromSnapshot() {
                return LoadResult(data: recovered.data, outcome: .recovered(snapshot: recovered.name, wasCorrupt: false))
            }
            DebugLog.log("数据文件不存在且无可用快照，创建空数据文件")
            return LoadResult(data: CalendarData(), outcome: .firstRun)
        }
        if let decoded = CalendarData.decode(bytes) {
            return LoadResult(data: decoded, bytes: bytes, outcome: .loaded)
        }
        if !readOnly {
            do {
                try SafeFile.quarantine(bytes, in: backupFolderURL, reason: "corrupt")
                DebugLog.log("数据文件损坏：已原样另存 corrupt- 副本")
            }
            catch {
                DebugLog.log("损坏文件隔离失败，禁止自动恢复覆盖：\(error)")
                return LoadResult(data: CalendarData(), outcome: .corrupt)
            }
        }
        if let recovered = restoreFromSnapshot() {
            return LoadResult(data: recovered.data, bytes: readOnly ? nil : bytes, outcome: .recovered(snapshot: recovered.name, wasCorrupt: true))
        }
        DebugLog.log("无可用每日快照，界面显示空数据（原文件保持不变）")
        return LoadResult(data: CalendarData(), bytes: readOnly ? nil : bytes, outcome: .corrupt)
    }

    private func restoreFromSnapshot() -> (data: CalendarData, name: String)? {
        for name in SafeFile.snapshotNames(in: backupFolderURL) {
            let url = backupFolderURL.appendingPathComponent(name)
            guard let bytes = try? Data(contentsOf: url),
                  let data = CalendarData.decode(bytes) else { continue }
            DebugLog.log("已从每日快照 \(name) 恢复：\(data.days.count) 天 / \(data.taskCount) 条任务")
            return (data, name)
        }
        return nil
    }
}
