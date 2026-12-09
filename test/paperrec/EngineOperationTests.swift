import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct EngineOperationTests {
    typealias F = EngineFixtures

    @Test func onlyWritesNotifyTheWindow() async throws {
        let events = Recorded()
        let engine = try F.engine(try F.module(), events: events)
        _ = try await engine.call(.library)
        #expect(events.all.isEmpty, "reads do not reload the window")
        _ = try await engine.call(.create_collection, ["name": "A"])
        #expect(events.all.count == 1)
    }

    @Test func foldersCreateRenameMoveAndRefuseClashesAndCycles() async throws {
        let root = try F.module()
        let engine = try F.engine(root)
        let a = try await engine.call(.create_collection, ["name": "RL"])["key"].string
        let again = try await engine.call(.create_collection, ["name": "RL"])
        #expect(again["key"].string == a && again["created"] == 0, "same name under the same parent is reused")
        let b = try await engine.call(.create_collection, ["name": "Offline", "parent": .string(a)])["key"].string
        await #expect(throws: PaperError("collection_cycle")) {
            try await engine.call(.move_collections, ["keys": .strings([a]), "parent": .string(b)])
        }
        _ = try await engine.call(.rename_collection, ["key": .string(b), "name": "Model"])
        let library = Library(try await engine.call(.library))
        #expect(library.folders[b]?.path == "RL/Model")
        _ = try await engine.call(.create_collection, ["name": "Other", "parent": .string(a)])
        await #expect(throws: PaperError("collection_name_collision")) {
            try await engine.call(.rename_collection, ["key": .string(b), "name": "Other"])
        }
    }

    @Test func mergeMovesPapersAndChildrenAndTrashingAFolderKeepsItsPapers() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let source = try F.folder(db, "Source"), target = try F.folder(db, "Target")
        let child = try F.folder(db, "Child", parent: source)
        let paper = try F.paper(db, "Paper", in: [source])
        _ = try await engine.call(.merge_collection, ["source": .string(source), "target": .string(target)])
        let merged = try F.library(db)
        #expect(merged.folders[source] == nil && merged.folders[child]?.parent == target)
        #expect(merged.items(in: .folder(target)).map(\.id) == [paper])
        _ = try await engine.call(.trash, ["resource": "collections", "keys": .strings([target])])
        let trashed = try F.library(db)
        #expect(trashed.items.map(\.id) == [paper] && trashed.items[0].collections.isEmpty, "papers survive a folder trash")
    }

    @Test func trashedPaperMovesItsPDFToTrash() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let folder = try F.folder(db, "RL")
        let pdf = root.appendingPathComponent("files/abc.pdf")
        try FileManager.default.createDirectory(at: pdf.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("%PDF".utf8).write(to: pdf)
        let paper = try F.paper(db, "With PDF", in: [folder], pdf: "files/abc.pdf")

        _ = try await engine.call(.trash, ["resource": "items", "keys": .strings([paper])])
        #expect(!FileManager.default.fileExists(atPath: pdf.path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("trash/\(paper).pdf").path))
        #expect(try F.library(db).items.isEmpty)
    }

    @Test func importingPDFsDedupesByContent() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let folder = try F.folder(db, "Imports")
        let source = root.appendingPathComponent("incoming")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let first = source.appendingPathComponent("first.pdf"), second = source.appendingPathComponent("second.pdf")
        try Data("%PDF-same".utf8).write(to: first)
        try Data("%PDF-same".utf8).write(to: second)

        let result = try await engine.call(.import_pdfs, ["paths": .strings([first.path, second.path]), "add": .strings([folder])])
        #expect(result["imported"] == 1 && result["keys"].strings.count == 2)
        #expect(Set(result["keys"].strings).count == 1, "identical content is one paper")
        let stored = try F.library(db).items
        #expect(stored.count == 1 && stored[0].collections == [folder] && stored[0].hasPDF)
        let files = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("files").path)
        #expect(files.count == 1)
    }

    @Test func fileItemsAddsAndRemovesMemberships() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let rl = try F.folder(db, "RL")
        let paper = try F.paper(db, "Paper")
        _ = try await engine.call(.file_items, ["keys": .strings([paper]), "add": .strings([rl])])
        #expect(try F.library(db).items[0].collections == [rl])
        _ = try await engine.call(.file_items, ["keys": .strings([paper]), "remove": .strings([rl])])
        #expect(try F.library(db).items[0].collections.isEmpty)
    }

    @Test func aStoredLibraryRefusesAnotherSchemaVersion() throws {
        let root = try F.module()
        _ = try LibraryDB(root: root)
        let url = root.appendingPathComponent("library.sqlite")
        let db = try SQLiteConnection(path: url.path)
        try db.exec("UPDATE schema_version SET version = 99")
        #expect(throws: PaperError("library_schema_mismatch")) { try LibraryDB(root: root) }
    }
}
