import FeatureKit
import Combine
import Foundation

@MainActor
final class SavePipeline: ObservableObject {
    @Published private(set) var failure: String?
    private(set) var savedRevision = -1

    let file: DataFile
    var fileURL: URL { file.fileURL }

    private let snapshot: () -> (data: CalendarData, revision: Int)
    private let onExternal: (CalendarData) throws -> Void
    private var lastWritten: Data?
    private var saveWork: DispatchWorkItem?
    private(set) var writesBlocked = false
    private var encoding: Int?
    private var generation = 0
    private let encodeQueue: DispatchQueue
    private let enqueueSave: ((DispatchWorkItem) -> Void)?
    private lazy var watcher = FileWatcher(url: fileURL) { [weak self] in self?.checkExternalChange() }

    init(file: DataFile, snapshot: @escaping () -> (data: CalendarData, revision: Int), onExternal: @escaping (CalendarData) throws -> Void,
         encodeQueue: DispatchQueue = DispatchQueue(label: "MyCalendar.encode", qos: .utility),
         enqueueSave: ((DispatchWorkItem) -> Void)? = nil) {
        self.file = file
        self.snapshot = snapshot
        self.onExternal = onExternal
        self.encodeQueue = encodeQueue
        self.enqueueSave = enqueueSave
    }

    func loaded(_ bytes: Data?, revision: Int, needsSave: Bool = false) {
        lastWritten = bytes
        savedRevision = bytes == nil || needsSave ? -1 : revision
    }

    var needsSave: Bool { snapshot().revision != savedRevision }

    func blockWrites(_ message: String) {
        cancelPending()
        writesBlocked = true
        failure = message
    }

    func unblockWrites() {
        writesBlocked = false
        failure = nil
    }

    func saveSoon() {
        guard !writesBlocked, saveWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.encodeLatest() }
        }
        saveWork = work
        if let enqueueSave { enqueueSave(work) }
        else { DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(250), execute: work) }
    }

    private func encodeLatest() {
        saveWork = nil
        guard encoding == nil else { return }
        let (data, revision) = snapshot()
        guard revision != savedRevision else { return }
        let request = generation
        encoding = request
        encodeQueue.async { [weak self] in
            let outcome = Self.encodeChecked(data)
            Task { @MainActor [weak self] in self?.complete(request, revision: revision, outcome: outcome) }
        }
    }

    @discardableResult
    func saveNow() -> Bool {
        guard !writesBlocked else { return true }
        cancelPending()
        generation &+= 1
        let (data, revision) = snapshot()
        guard revision != savedRevision else { return true }
        land(revision, Self.encodeChecked(data))
        return !needsSave
    }

    private func complete(_ request: Int, revision: Int, outcome: Result<Data, SaveError>) {
        guard encoding == request else { return }
        encoding = nil
        guard request == generation else {
            if needsSave { saveSoon() }
            return
        }
        land(revision, outcome)
    }

    private func land(_ revision: Int, _ outcome: Result<Data, SaveError>) {
        guard !writesBlocked, revision > savedRevision else { return }
        switch outcome {
        case .success(let bytes):
            write(bytes, revision: revision)
            if failure == nil && needsSave { saveSoon() }
        case .failure(let error):
            fail(error.message)
        }
    }

    private func write(_ bytes: Data, revision: Int) {
        if lastWritten == bytes {
            markWritten(revision)
            return
        }
        do {
            if let disk = try? Data(contentsOf: fileURL), disk != lastWritten, try takeExternal(disk) { return }
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try SafeFile.writeAtomic(bytes, to: fileURL)
            lastWritten = bytes
            markWritten(revision)
            watcher.rearm()
        } catch {
            fail("\(error)")
        }
    }

    private func markWritten(_ revision: Int) {
        failure = nil
        savedRevision = max(savedRevision, revision)
    }

    private func cancelPending() { saveWork?.cancel(); saveWork = nil }

    private func fail(_ message: String) {
        failure = message
        DebugLog.log("保存失败: \(message)")
    }

    struct SaveError: Error, Sendable { let message: String }

    nonisolated static func encodeChecked(_ data: CalendarData) -> Result<Data, SaveError> {
        do {
            let bytes = try data.encode()
            guard CalendarData.decode(bytes) == data else {
                return .failure(SaveError(message: "编码回读自检失败，内存数据保留"))
            }
            return .success(bytes)
        } catch {
            return .failure(SaveError(message: "\(error)"))
        }
    }

    func startWatching() { watcher.start() }

    func checkExternalChange() {
        guard let bytes = try? Data(contentsOf: fileURL), bytes != lastWritten else { return }
        do {
            if try takeExternal(bytes) {
                let data = snapshot().data
                DebugLog.log("外部修改已重载：天数=\(data.days.count) 任务=\(data.taskCount)")
            } else {
                DebugLog.log("外部修改的内容无法解析：已另存 corrupt- 副本，界面保持当前数据")
            }
        } catch { fail("\(error)") }
    }

    private func takeExternal(_ disk: Data) throws -> Bool {
        guard let decoded = CalendarData.decode(disk) else {
            try SafeFile.quarantine(disk, in: file.backupFolderURL, reason: "corrupt")
            lastWritten = disk
            savedRevision = -1
            return false
        }
        try onExternal(decoded)
        lastWritten = disk
        return true
    }

    func keepConflict(_ mine: CalendarData) throws {
        guard needsSave else { return }
        let bytes = try mine.encode()
        if bytes != lastWritten {
            try SafeFile.quarantine(bytes, in: file.backupFolderURL, reason: "conflict")
        }
    }

    func adopted(revision: Int) {
        cancelPending()
        generation &+= 1
        unblockWrites()
        savedRevision = revision
    }

    func dailyBackup(dayKey: String) {
        guard !writesBlocked else { return }
        let created = SafeFile.saveDailySnapshot(source: fileURL, folder: file.backupFolderURL, dayKey: dayKey) {
            saveNow()
        }
        if let created { DebugLog.log("已创建每日快照 \(created)") }
    }
}
