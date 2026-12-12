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

    @Test func mergeMovesPapersAndDeletingAFolderDeletesItsPapersAndPDFs() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let source = try F.folder(db, "Source"), target = try F.folder(db, "Target")
        let child = try F.folder(db, "Child", parent: source)
        let paper = try F.paper(db, "Paper", in: source)
        let nested = try F.paper(db, "Nested", in: child, pdf: try F.pdf(root))
        _ = try await engine.call(.merge_collection, ["source": .string(source), "target": .string(target)])
        let merged = try F.library(db)
        #expect(merged.folders[source] == nil && merged.folders[child]?.parent == target)
        #expect(merged.items(in: .folder(target)).map(\.id) == [paper] && merged.folders[target]?.total == 2)
        _ = try await engine.call(.delete, ["resource": "collections", "keys": .strings([target])])
        let after = try F.library(db)
        #expect(after.items.isEmpty && after.folders.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("files/\(nested).pdf").path))
    }

    @Test func importingTheSamePDFTwiceMakesIndependentCopies() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let a = try F.folder(db, "A"), b = try F.folder(db, "B")
        let source = try F.pdf(root)
        let first = try await engine.call(.import_pdfs, ["paths": .strings([source.path]), "folder": .string(a)])["keys"].strings
        let second = try await engine.call(.import_pdfs, ["paths": .strings([source.path]), "folder": .string(b)])["keys"].strings
        let library = try F.library(db)
        #expect(library.items(in: .folder(a)).map(\.id) == first && library.items(in: .folder(b)).map(\.id) == second && first != second)
        _ = try await engine.call(.delete, ["resource": "items", "keys": .strings(first)])
        let files = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("files").path)
        #expect(files == ["\(second[0]).pdf"], "deleting one copy removes only its own PDF")
        #expect(try F.library(db).items.map(\.id) == second)
    }

    @Test func movingPapersChangesTheirOnlyFolder() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let rl = try F.folder(db, "RL"), cv = try F.folder(db, "CV")
        let paper = try F.paper(db, "Paper", in: rl)
        _ = try await engine.call(.move_items, ["keys": .strings([paper]), "folder": .string(cv)])
        let library = try F.library(db)
        #expect(library.items(in: .folder(rl)).isEmpty && library.items(in: .folder(cv)).map(\.id) == [paper])
    }

    @Test func manualOrderOverridesDateAndPersists() async throws {
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let engine = try F.engine(root)
        let rl = try F.folder(db, "RL")
        let a = try F.paper(db, "A", in: rl), b = try F.paper(db, "B", in: rl), c = try F.paper(db, "C", in: rl)
        #expect(try F.library(db).items(in: .folder(rl)).map(\.id) == [a, b, c])
        let order = Library.reordered([a, b, c], moving: [c], before: a)
        _ = try await engine.call(.reorder, ["folder": .string(rl), "keys": .strings(order)])
        let d = try F.paper(db, "D", in: rl)
        #expect(try Library(try LibraryDB(root: root).snapshot()).items(in: .folder(rl)).map(\.id) == [c, a, b, d])
    }
}
