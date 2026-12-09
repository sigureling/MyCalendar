import Foundation
import Testing
@testable import AlbumFeature

@Suite struct AlbumTests {
    private func read(_ url: URL) -> String? {
        (try? Data(contentsOf: url)).map { String(decoding: $0, as: UTF8.self) }
    }

    @Test func planningAvoidsCollisionsAndCycles() {
        let root = URL(fileURLWithPath: "/p"), a = root.appendingPathComponent("a"), x = root.appendingPathComponent("x.jpg")
        let plan = AlbumPlanner.move([x, a], into: a) { _ in ["X.JPG"] }
        #expect(plan.moves == [AlbumMove(from: x, to: a.appendingPathComponent("x 2.jpg"))])
        #expect(CaptureMonth.date(exif: "2024:05:03 10:00:00") != nil && CaptureMonth.date(exif: "0000:00:00 00:00:00") == nil)
    }

    @Test func librarySplitsShelvesAndRowsFillWidth() {
        let root = URL(fileURLWithPath: "/p")
        func folder(_ path: String, _ children: [AlbumFolder]? = nil) -> AlbumFolder {
            AlbumFolder(url: root.appendingPathComponent(path), name: (path as NSString).lastPathComponent, children: children)
        }
        let library = AlbumLibrary([folder("摄影集", [folder("摄影集/冰岛", [folder("摄影集/冰岛/sub")])]), folder("视频"),
                                    folder("截图", [folder("截图/2024")])])
        #expect(library.series.map(\.name) == ["冰岛"] && library.series.allSatisfy { $0.children == nil })
        #expect(library.videos.isEmpty && library.folders.map(\.name) == ["截图"] && library.folders[0].children?.count == 1)
        #expect(AlbumLibrary.shelf(of: root.appendingPathComponent("摄影集/冰岛"), root: root) == .series)
        #expect(AlbumLibrary.shelf(of: root.appendingPathComponent("摄影集/冰岛/sub"), root: root) == nil)
        #expect(AlbumLibrary.shelf(of: root.appendingPathComponent("摄影集"), root: root) == nil)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day: TimeInterval = 86_400
        let shots: [(String, Date)] = [("b.jpg", Date(timeIntervalSince1970: day + 10)), ("c.jpg", Date(timeIntervalSince1970: 5)),
                                       ("a.jpg", Date(timeIntervalSince1970: day + 10)), ("d.jpg", Date(timeIntervalSince1970: day + 500))]
        let days = ShotDays.group(shots, date: { $0.1 }, name: { $0.0 }, calendar: calendar)
        #expect(days.map { $0.day } == [Date(timeIntervalSince1970: day), Date(timeIntervalSince1970: 0)])
        #expect(days.map { $0.items.map { $0.0 } } == [["d.jpg", "a.jpg", "b.jpg"], ["c.jpg"]])

        let rows = JustifiedRows.layout([1.5, 1, 0.75, 2, 1, 1], width: 600, target: 200, spacing: 6)
        #expect(rows.map(\.items) == [0..<3, 3..<5, 5..<6])
        let first = rows[0]
        let used = [1.5, 1, 0.75].reduce(0) { $0 + $1 * first.height } + 12
        #expect(abs(used - 600) < 0.001 && first.height <= 200 && rows[2].height == 200)
    }

    @Test func movesNeverOverwriteAndUndoKeepsFiles() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("album-\(UUID().uuidString)").resolvingSymlinksInPath()
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let a = root.appendingPathComponent("a.jpg"), b = root.appendingPathComponent("b.jpg")
        try Data("A".utf8).write(to: a); try Data("B".utf8).write(to: b)

        #expect(throws: AlbumFailure.self) { try AlbumMover.apply(AlbumPlan(label: "", moves: [AlbumMove(from: a, to: b)]), root: root) }
        #expect(throws: AlbumFailure.self) {
            try AlbumMover.apply(AlbumPlan(label: "", moves: [AlbumMove(from: a, to: root.deletingLastPathComponent().appendingPathComponent("a.jpg"))]), root: root)
        }
        let shots = root.appendingPathComponent("截图")
        try fm.createDirectory(at: shots, withIntermediateDirectories: false)
        let moved = try AlbumMover.apply(AlbumPlanner.move([b], into: shots, names: AlbumFiles.names), root: root)
        #expect(read(shots.appendingPathComponent("b.jpg")) == "B" && read(b) == nil)
        try AlbumMover.revert(moved)
        #expect(read(b) == "B")

        let series = try #require(AlbumPlanner.shelfItem("冰岛", on: .series, root: root, names: AlbumFiles.names))
        let made = try AlbumMover.apply(series, root: root)
        let iceland = root.appendingPathComponent("摄影集/冰岛")
        let added = iceland.appendingPathComponent("a.jpg")
        try Data("X".utf8).write(to: added)
        #expect(throws: AlbumFailure.self) { try AlbumMover.revert(made) }
        #expect(read(a) == "A" && read(b) == "B" && read(added) == "X")

        let copies = AlbumPlanner.move([a, b, added], into: iceland, names: AlbumFiles.names).moves
        #expect(copies.map { $0.to.lastPathComponent } == ["a 2.jpg", "b.jpg"])
        #expect(try AlbumMover.copy(copies, root: root).count == 2)
        #expect(read(a) == "A" && read(b) == "B" && read(added) == "X")
        #expect(read(iceland.appendingPathComponent("a 2.jpg")) == "A" && read(iceland.appendingPathComponent("b.jpg")) == "B")
        #expect(throws: AlbumFailure.self) { try AlbumMover.copy([AlbumMove(from: a, to: added)], root: root) }
        #expect(read(added) == "X")
    }

    @Test func folderStampSeesChangesThroughTheSameURL() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("album-\(UUID().uuidString)")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }
        let before = AlbumFiles.stamp(folder)
        try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: folder.path)
        #expect(AlbumFiles.stamp(folder) != before)
    }

    @Test func sourceOnlyDeletesToSystemTrash() throws {
        var trashCalls = 0
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("features/AlbumFeature")
        for path in FileManager.default.enumerator(atPath: dir.path)?.allObjects as? [String] ?? [] where path.hasSuffix(".swift") {
            let text = try String(contentsOf: dir.appendingPathComponent(path), encoding: .utf8)
            for call in ["removeItem", "unlink(", "recycle(", "replaceItem", "createFile(", "CGImageDestinationCreateWithURL"] {
                #expect(!text.contains(call), "\(path) 调用了 \(call)")
            }
            #expect(text.components(separatedBy: "write(to:").count == text.components(separatedBy: ".withoutOverwriting").count, "\(path) 写文件必须拒绝覆盖")
            trashCalls += text.components(separatedBy: "trashItem").count - 1
        }
        #expect(trashCalls == 1, "删除只能走系统废纸篓，且只在一处")
    }
}
