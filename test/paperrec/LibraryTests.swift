import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct LibraryTests {
    private func folder(_ id: String, _ name: String, _ parent: String = "") -> JSONValue {
        ["id": .string(id), "name": .string(name), "parent": .string(parent)]
    }
    private func paper(_ id: String, _ title: String, date: String = "", in folders: [String] = [], pdf: Bool = false) -> JSONValue {
        ["id": .string(id), "title": .string(title), "authors": .strings([]), "date": .string(date),
         "added": "2026-10-01T00:00:00Z", "collections": .strings(folders), "pdf_path": pdf ? .string("/tmp/\(id).pdf") : .null]
    }
    private var tree: [JSONValue] {
        [folder("B", "02_脑科学"), folder("A", "01_强化学习"), folder("A2", "世界模型", "A"), folder("A1", "离线 RL", "A"), folder("A11", "基准", "A1"), folder("E", "空的")]
    }

    @Test func treeOrderCountsAndRows() {
        let library = Library(papers: [paper("P1", "CQL", in: ["A1", "A11"]), paper("P2", "IQL", in: ["A11"]), paper("P3", "Dreamer", in: ["A2", "B"]), paper("P4", "Loose"),
                                       paper("P5", "Ghost folder", in: ["GONE"])], folders: tree)
        #expect(library.roots == ["A", "B", "E"], "siblings by name, numeric prefixes in order")
        #expect(library.treeOrder() == ["A", "A1", "A11", "A2", "B", "E"])
        #expect(library.folders["A11"]?.path == "01_强化学习/离线 RL/基准")
        #expect(library.folders["A1"]?.direct == 1 && library.folders["A1"]?.total == 2, "P1 counts once in A1 and its subtree")
        #expect(library.folders["A"]?.total == 3 && library.folders["A"]?.direct == 0)
        #expect(library.subtree("A1") == ["A1", "A11"] && library.depth("A11") == 2)
        #expect(library.items(in: .folder("A11")).map(\.id).sorted() == ["P1", "P2"])
        #expect(library.rows(expanded: ["A"]).map(\.key) == ["A", "A1", "A2", "B", "E"])
    }

    @Test func itemsDatesAndPDFs() {
        let library = Library(papers: [paper("P1", "Old", date: "2019"), paper("P2", "Newer", date: "2024-06"),
                                       paper("P3", "Newest", date: "2024-07-02", pdf: true)], folders: [])
        #expect(Library.year("2024-07-02") == 2024 && Library.year("Spring 2021") == 2021)
        #expect(library.items.map(\.id).count == 3 && library.items.first { $0.id == "P3" }?.hasPDF == true)
        #expect(library.items.first { $0.id == "P1" }?.yearText == "2019")
    }

    @Test func namingStamps() {
        #expect(Naming.leaf("learn/神经/01_解码") == "解码" && Naming.leaf("02_") == "02_")
        #expect(Naming.segments("learn/01_音视频交互/99 其他") == ["learn", "音视频交互", "其他"])
        #expect(Naming.trail("01_强化学习/离线 RL") == "强化学习 › 离线 RL")
        #expect(Naming.tint("神经/解码", slots: 6) == Naming.tint("02_神经/编码", slots: 6))
    }
}
