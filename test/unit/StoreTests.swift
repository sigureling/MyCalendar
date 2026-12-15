import CoreGraphics
import FeatureKit
import Foundation
import Testing
@testable import MyCalCore

@Suite @MainActor struct StoreTests {

    @Test func loadsValidFileOrAsksForRebuild() throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        var data = CalendarData()
        data.setTasks([TaskItem(text: "甲")], on: "2026-10-13")
        try writeData(data, to: root)
        let result = DataFile(root: root).load()
        #expect(result.data == data && result.outcome == .loaded && result.bytes != nil)

        let empty = makeTempRoot()
        defer { cleanupTempRoot(empty) }
        let missing = DataFile(root: empty).load()
        #expect(missing.data == CalendarData())
        #expect(missing.outcome == .firstRun && missing.needsSave)
    }

    @Test func badFileKeepsOriginalAndQuarantines() throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        let file = DataFile(root: root)
        try FileManager.default.createDirectory(at: file.fileURL, withIntermediateDirectories: true)
        let result = file.load()
        #expect(result.outcome == .unreadable && !result.needsSave)
        let store = DataStore(root: root)
        store.refreshToday()
        store.setWindowSize(CGSize(width: 800, height: 600))
        #expect(store.flush())
        #expect(try FileManager.default.contentsOfDirectory(atPath: file.fileURL.path).isEmpty,
                "读不出来的文件不能被空数据覆盖")

        let corruptRoot = makeTempRoot()
        defer { cleanupTempRoot(corruptRoot) }
        let broken = "{ half written"
        let first = DataStore(root: corruptRoot)
        try Data(broken.utf8).write(to: first.saver.fileURL)
        let second = DataStore(root: corruptRoot)
        #expect(second.data.days.isEmpty)
        second.refreshToday()
        #expect(second.flush())
        #expect(String(data: try Data(contentsOf: second.saver.fileURL), encoding: .utf8) == broken)
        let quarantined = try FileManager.default.contentsOfDirectory(atPath: second.saver.file.backupFolderURL.path)
            .filter { $0.hasPrefix("corrupt-") }
        #expect(quarantined.count == 1)
    }

    @Test func readOnlyNeverQuarantinesOrCreates() throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        let file = DataFile(root: root)
        let missing = file.load(readOnly: true)
        #expect(missing.outcome == .firstRun && missing.bytes == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)

        try FileManager.default.createDirectory(at: file.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bad = Data("NOT JSON".utf8)
        try bad.write(to: file.fileURL)
        let corrupt = file.load(readOnly: true)
        #expect(corrupt.outcome == .corrupt)
        #expect(try Data(contentsOf: file.fileURL) == bad)
        #expect(!FileManager.default.fileExists(atPath: file.backupFolderURL.path))
    }

    @Test func corruptFileIsQuarantinedAndRecovered() throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        var snapshot = CalendarData()
        snapshot.setTasks([TaskItem(text: "快照内容")], on: "2026-10-13")
        let backup = root.appendingPathComponent("backups/mycalendar-2026-10-13.json")
        try FileManager.default.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
        try snapshot.encode().write(to: backup)
        let file = root.appendingPathComponent("data/mycalendar.json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("NOT JSON".utf8).write(to: file)

        let result = DataFile(root: root).load()
        #expect(result.data == snapshot)
        #expect(result.outcome == .recovered(snapshot: "mycalendar-2026-10-13.json", wasCorrupt: true))
        let corrupt = try #require(try FileManager.default.contentsOfDirectory(atPath: backup.deletingLastPathComponent().path)
            .first { $0.hasPrefix("corrupt-") })
        #expect(try Data(contentsOf: backup.deletingLastPathComponent().appendingPathComponent(corrupt))
                == Data("NOT JSON".utf8), "损坏文件一个字节都不丢")
    }

    @Test func dailySnapshotOncePerDayAndPrunes() throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        let source = root.appendingPathComponent("data/mycalendar.json")
        let folder = root.appendingPathComponent("backups")
        #expect(SafeFile.saveDailySnapshot(source: source, folder: folder, dayKey: "2026-10-26") == nil)
        try writeData(CalendarData(), to: root)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for day in 1...5 { try Data().write(to: folder.appendingPathComponent("mycalendar-2026-10-0\(day).json")) }
        try Data().write(to: folder.appendingPathComponent("conflict-x.json"))

        #expect(SafeFile.saveDailySnapshot(source: source, folder: folder, dayKey: "2026-10-26", keep: 3)
                == "mycalendar-2026-10-26.json")
        #expect(SafeFile.snapshotNames(in: folder) == ["mycalendar-2026-10-26.json",
                                                       "mycalendar-2026-10-05.json",
                                                       "mycalendar-2026-10-04.json"])
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("conflict-x.json").path))
        #expect(SafeFile.saveDailySnapshot(source: source, folder: folder, dayKey: "2026-10-26") == nil)
    }

    @Test func firstRunAndPreviewIsolation() {
        withStore { store in
            #expect(FileManager.default.fileExists(atPath: store.saver.fileURL.path))
            #expect(store.data.days.isEmpty)
        }
        let preview = DataStore(previewData: CalendarData())
        #expect(!preview.saver.fileURL.path.hasPrefix(DataFile.locateRoot().path + "/"))
        #expect(preview.saver.fileURL.path.hasPrefix(FileManager.default.temporaryDirectory.path))
        #expect(preview.flush())
        try? FileManager.default.removeItem(at: preview.saver.file.root)
    }

    @Test func todayPreservesViewAndCommitsThePreviousDay() {
        withStore { store in
            store.shiftMonth(by: -1)
            #expect(!store.navigation.shows(store.today))
            store.goToToday()
            #expect(store.selectedDay == nil && store.navigation.shows(store.today))

            let old = PlanStats.yesterdayKey(store.today)
            store.openDay(old)
            let id = store.planTime(start: 480, end: 540, day: old)
            store.draft(.day(old), text: "出发", field: .title(id))
            store.goToToday()
            #expect(store.selectedDay == store.todayKey && !store.isEditing)
            #expect(store.data.tasks(on: old).first?.text == "08:00-09:00 出发")
            #expect(store.data.tasks(on: store.todayKey).isEmpty)
        }
    }

    @Test func settingsPersistWithoutUndo() {
        withStore { store in
            store.setReferenceDate(testDate("2026-10-01"))
            #expect(store.data.settings.referenceDate == "2026-10-01")
            store.setWindowSize(CGSize(width: 640.4, height: 800.2))
            store.saver.saveNow()
            #expect(DataStore(root: store.saver.file.root).data.settings.windowSize
                    == WindowSize(width: 640, height: 800), "尺寸与基准日期跟着数据文件走")
            store.setWindowSize(nil)
            #expect(store.data.settings.windowSize == nil)
            for style in VisualStyle.allCases where style != .standard {
                store.setStyle(style)
                store.saver.saveNow()
                #expect(DataStore(root: store.saver.file.root).data.settings.style == style)
                #expect(Theme.style(style).style == style)
            }
            store.setStyle(.standard)
            #expect(store.data.settings.style == nil)
            #expect(!store.canUndo, "设置不进撤销栈")
        }
    }

    @Test func habitEditingAndHistory() {
        withStore { store in
            for name in "跑步\n读书".split(separator: "\n") { store.addTask(.daily, text: String(name), edit: false) }
            let run = store.data.daily[0].id
            store.toggle(.daily, id: run)
            #expect(store.data.daily.allSatisfy { !$0.done })
            #expect(store.data.dailyHistory[store.todayKey] == [run.uuidString])

            @MainActor func rows() -> [PlanStats.Row] {
                PlanStats.rows(history: store.data.dailyHistory, daily: store.data.daily, today: store.today)
            }
            #expect(rows().map(\.text) == ["跑步", "读书"] && rows()[0].done && !rows()[1].done)

            store.beginEditing(.daily, field: .title(run))
            store.commit(.daily, text: "晨跑", field: .title(run))
            #expect(rows().map(\.text) == ["晨跑", "读书"] && rows()[0].done, "改名保留今日完成")
            for name in ["", "再改一次"] {
                store.beginEditing(.daily, field: .title(run))
                store.commit(.daily, text: name, field: .title(run))
                #expect(store.data.daily.first?.created != nil && store.data.daily.first?.text == name,
                        "清空只是未命名，身份与创建日期不变")
            }
            #expect(store.data.dailyHistory[store.todayKey] == [run.uuidString], "改名不动打点")

            store.removeTask(TaskReference(target: .daily, id: run))
            #expect(rows().map(\.text) == ["读书"] && store.data.dailyHistory.isEmpty)
            store.undo()
            #expect(store.data.dailyHistory[store.todayKey] == [run.uuidString], "撤销连同打点恢复")

            store.beginEditing(.daily, field: .requirement(run))
            store.commit(.daily, text: "每周三次", field: .requirement(run))
            #expect(store.data.daily.first?.requirement == "每周三次" && store.data.daily.first?.text == "再改一次")
            store.saver.saveNow()
            #expect(DataStore(root: store.saver.file.root).data.daily.first?.requirement == "每周三次")
            store.beginEditing(.daily, field: .requirement(run))
            store.commit(.daily, text: "  ", field: .requirement(run))
            #expect(store.data.daily.first?.requirement == nil, "清空即删键")
        }
    }

    @Test func rolloverEndsEditingAndClearsUndo() {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        let habit = TaskItem(text: "跑步", created: "2026-10-14")
        let seed = CalendarData(daily: [habit], dailyHistory: ["2026-10-14": [habit.id.uuidString]])
        let store = DataStore(root: root, previewData: seed)
        store.addTask(.daily, text: "读书", edit: false)
        store.beginEditing(.daily, field: .title(habit.id))
        store.registerEditorCommit { store.finishEditing() }
        store.refreshToday(now: testDate("2026-10-17"))
        #expect(!store.isEditing && !store.canUndo)
        #expect(store.todayKey == "2026-10-17")
        #expect(store.data.dailyHistory["2026-10-14"] == [habit.id.uuidString], "历史不随跨天改写")
        store.saver.saveNow()
        #expect((try? Data(contentsOf: store.saver.fileURL)).flatMap(CalendarData.decode) == store.data)
        store.refreshToday(now: testDate("2026-10-17"))
        let snapshot = root.appendingPathComponent("backups/mycalendar-2026-10-17.json")
        #expect((try? Data(contentsOf: snapshot)).flatMap(CalendarData.decode) == store.data,
                "当天快照先落盘再复制，内容与内存一致")
    }

    @Test func draftSurvivesWithoutCommit() {
        withStore { store in
            store.beginEditing(.backlog)
            store.draft(.backlog, text: "写到一半的任务")
            #expect(!store.canUndo)
            store.saver.saveNow()
            #expect(DataStore(root: store.saver.file.root).data.backlog.map(\.text) == ["写到一半的任务"])
        }
    }

    @Test func failedSaveStaysDirtyAndRecovers() throws {
        try withStore { store in
            let target = EditTarget.backlog
            store.addTask(target, text: "目标", edit: false)
            #expect(store.saver.saveNow())
            let original = try Data(contentsOf: store.saver.fileURL)
            let blocker = store.saver.fileURL.appendingPathExtension("tmp")
            try FileManager.default.createDirectory(at: blocker, withIntermediateDirectories: false)
            store.beginEditing(target)
            store.draft(target, text: "目标\n尚未落盘")
            store.finishEditing()
            #expect(!store.saver.saveNow() && store.saver.failure != nil)
            #expect(try Data(contentsOf: store.saver.fileURL) == original)
            #expect(store.data.tasks(for: target).map(\.text) == ["目标", "尚未落盘"])
            try? FileManager.default.removeItem(at: blocker)
            #expect(store.saver.saveNow() && store.saver.failure == nil)
            #expect(CalendarData.decode(try Data(contentsOf: store.saver.fileURL)) == store.data)
        }
    }

    @Test func externalReloadEndsTheSessionFirst() throws {
        try withStore { store in
            let target = EditTarget.backlog
            store.addTask(target, text: "目标", edit: false)
            #expect(store.saver.saveNow())
            store.beginEditing(target)
            store.draft(target, text: "目标\n本机草稿")
            var external = store.data
            external.backlog.removeAll()
            try external.encode().write(to: store.saver.fileURL)
            store.saver.checkExternalChange()
            store.draft(target, text: "过时回调")
            store.commit(target, text: "过时提交")
            #expect(store.data.backlog.isEmpty && !store.canUndo)
            let names = try FileManager.default.contentsOfDirectory(atPath: store.saver.file.backupFolderURL.path)
            let conflict = try #require(names.first { $0.hasPrefix("conflict-") })
            let saved = try #require(CalendarData.decode(try Data(contentsOf: store.saver.file.backupFolderURL.appendingPathComponent(conflict))))
            #expect(saved.tasks(for: target).map(\.text) == ["目标", "本机草稿"])
        }
    }

    @Test func droppingAStartedWatcherReleasesItsFileDescriptor() async throws {
        let root = makeTempRoot()
        defer { cleanupTempRoot(root) }
        let file = root.appendingPathComponent("mycalendar.json")
        try Data("{}".utf8).write(to: file)
        let before = openFileDescriptorCount()
        do {
            var watcher: FileWatcher? = FileWatcher(url: file) { }
            watcher?.start()
            try? await Task.sleep(nanoseconds: 20_000_000)
            watcher = nil
        }
        #expect(await waitUntil { openFileDescriptorCount() <= before })
    }

}

@MainActor
final class PipelineHost {
    var data = CalendarData() { didSet { revision += 1 } }
    private(set) var revision = 0
    private(set) var adoptedCount = 0
    let root = makeTempRoot()
    lazy var file = DataFile(root: root)
    var enqueueSave: ((DispatchWorkItem) -> Void)?
    var encodeQueue = DispatchQueue(label: "test.encode")
    lazy var pipeline: SavePipeline = SavePipeline(
        file: file,
        snapshot: { [unowned self] in (data, revision) },
        onExternal: { [unowned self] decoded in
            adoptedCount += 1
            if decoded != data {
                try pipeline.keepConflict(data)
                data = decoded
            }
            pipeline.adopted(revision: revision)
        }, encodeQueue: encodeQueue, enqueueSave: enqueueSave)

    func backups(_ prefix: String) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(
            atPath: root.appendingPathComponent("backups").path)) ?? []
        return names.filter { $0.hasPrefix(prefix) }
    }

    func disk() -> CalendarData? {
        (try? Data(contentsOf: pipeline.fileURL)).flatMap(CalendarData.decode)
    }

    deinit { cleanupTempRoot(root) }
}

@Suite @MainActor struct SavePipelineTests {
    @Test func saveSoonCoalescesBurstsAndSkipsUnchangedRevision() async throws {
        let host = PipelineHost()
        var pending: [DispatchWorkItem] = []
        host.enqueueSave = { pending.append($0) }
        for i in 0..<100 {
            host.data.backlog = [TaskItem(text: "\(i)")]
            host.pipeline.saveSoon()
        }
        #expect(pending.count == 1, "持续输入不重复排队")
        #expect(host.pipeline.saveNow() && pending[0].isCancelled)
        #expect(host.disk() == host.data && !host.pipeline.needsSave)

        let modified = try FileManager.default.attributesOfItem(atPath: host.pipeline.fileURL.path)[.modificationDate]
        #expect(host.pipeline.saveNow())
        let after = try FileManager.default.attributesOfItem(atPath: host.pipeline.fileURL.path)[.modificationDate]
        #expect(modified as? Date == after as? Date, "版本未变不碰磁盘")

        host.data.backlog = [TaskItem(text: "立即")]
        host.pipeline.saveSoon()
        host.pipeline.saveSoon()
        #expect(pending.count == 2, "合并连续保存")
        pending[1].perform()
        #expect(await waitUntil { host.disk() == host.data })
        #expect(host.pipeline.failure == nil)
    }

    @Test func validExternalChangeAdoptsWithConflictCopy() throws {
        let host = PipelineHost()
        host.data.backlog = [TaskItem(text: "本机")]
        host.pipeline.saveNow()
        var clean = CalendarData()
        clean.backlog = [TaskItem(text: "干净外部")]
        try clean.encode().write(to: host.pipeline.fileURL)
        host.pipeline.checkExternalChange()
        #expect(host.adoptedCount == 1 && host.data == clean)
        #expect(host.backups("conflict-").isEmpty, "无未保存草稿时不产生冲突副本")

        host.data.backlog.append(TaskItem(text: "未保存草稿"))
        var external = CalendarData()
        external.backlog = [TaskItem(text: "外部")]
        try external.encode().write(to: host.pipeline.fileURL)
        host.pipeline.checkExternalChange()
        #expect(host.adoptedCount == 2 && host.data == external)
        #expect(host.backups("conflict-").count == 1)
        host.pipeline.checkExternalChange()
        #expect(host.adoptedCount == 2)
    }

    @Test func corruptExternalIsQuarantinedAndRepaired() throws {
        let host = PipelineHost()
        host.data.backlog = [TaskItem(text: "好数据")]
        host.pipeline.saveNow()
        try Data("{ 坏".utf8).write(to: host.pipeline.fileURL)
        host.pipeline.checkExternalChange()
        #expect(host.adoptedCount == 0 && host.backups("corrupt-").count == 1)
        #expect(host.pipeline.needsSave)
        host.pipeline.saveNow()
        #expect(host.disk() == host.data)
    }

    @Test func failedBackupKeepsBothVersions() throws {
        let host = PipelineHost()
        host.data.backlog = [TaskItem(text: "原始")]
        host.pipeline.saveNow()
        host.data.backlog = [TaskItem(text: "本机草稿")]
        let mine = host.data
        var external = CalendarData()
        external.backlog = [TaskItem(text: "外部")]
        let bytes = try external.encode()
        try bytes.write(to: host.pipeline.fileURL)
        try Data().write(to: host.file.backupFolderURL)
        host.pipeline.checkExternalChange()
        #expect(host.data == mine && host.pipeline.failure != nil)
        #expect(!host.pipeline.saveNow())
        #expect(try Data(contentsOf: host.pipeline.fileURL) == bytes)
    }

}
