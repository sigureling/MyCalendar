import AppKit
import Testing
@testable import NotesFeature

@MainActor
@Suite struct NotesEditorTests {
    private func temp() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mycal-notes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func storeKeepsTreeFilesAndLinksInStep() throws {
        let root = try temp()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NoteStore(root: root)
        let a = try #require(store.create(in: "", title: "实验 A"))
        let b = try #require(store.create(in: "", title: "实验 A"))
        let child = try #require(store.create(in: a, title: "第 1 天"))
        #expect(b == "实验 A 2" && store.tree.kids(a) == [child])
        store.save([Block(.page(store.link(to: child, from: a)), InlineText(plain: "第 1 天")), Block(.image("../assets/x.png"))], to: a)

        let renamed = store.rename(a, to: "细胞培养")
        #expect(renamed == "细胞培养" && store.tree.kids(renamed) == ["细胞培养/第 1 天"])
        #expect(store.load(renamed).first?.kind == .page("细胞培养/第 1 天.md"))

        let moved = try #require(store.move(renamed, into: b))
        #expect(moved == "实验 A 2/细胞培养" && store.tree.kids("") == ["实验 A 2"])
        #expect(store.load(moved).map(\.kind) == [.page("细胞培养/第 1 天.md"), .image("../../assets/x.png")])
        #expect(NoteStore(root: root).tree == store.tree)

        _ = store.move(moved, into: "", before: b)
        #expect(store.tree.kids("") == ["细胞培养", "实验 A 2"])
        store.delete("细胞培养")
        #expect(store.tree.kids("") == ["实验 A 2"] && !FileManager.default.fileExists(atPath: store.url(of: "细胞培养").path))
    }

    @Test func typingShortcutsSplitAndUndo() throws {
        let root = try temp()
        defer { try? FileManager.default.removeItem(at: root) }
        let view = BlockTextView(render: Render(style: .plain, resolve: { root.appendingPathComponent($0) }))
        let window = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: 700, height: 500), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        window.makeFirstResponder(view)
        view.load([])
        func type(_ text: String) { for ch in text { view.insertText(String(ch), replacementRange: view.selectedRange()) } }
        type("# 结果")
        view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        type("- [] 复测")
        view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        type("pH **7.4**")
        #expect(view.blocks.map(\.kind) == [.heading(1), .todo(false), .todo(false)])
        #expect(view.blocks.last?.text.runs == [Run("pH "), Run("7.4", marks: [.bold])])
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        view.doCommand(by: #selector(NSResponder.insertTab(_:)))
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        #expect(view.blocks.count == 2 && view.blocks[1].children.count == 1)
        view.undoManager?.undo()
        #expect(Markdown.serialize(view.blocks) == "# 结果\n\n- [ ] 复测\n- [ ] pH **7.4**\n")
    }
}
