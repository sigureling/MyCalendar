import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct LibraryTests {
    typealias F = EngineFixtures

    @Test func snapshotBuildsTreeCountsRowOrderAndItems() {
        let library = Library(papers: [F.paperRow("P1", "Old", date: "2019", in: "A1"),
            F.paperRow("P2", "Newer", date: "2024-06", in: "A11"),
            F.paperRow("P3", "Newest", date: "2024-07-02", in: "A2", pdf: true),
            F.paperRow("P5", "Ghost", in: "GONE")],
            folders: [F.folderRow("B", "02_脑科学"), F.folderRow("A", "01_强化学习"), F.folderRow("A2", "世界模型", "A"),
                F.folderRow("A1", "离线 RL", "A"), F.folderRow("A11", "基准", "A1"), F.folderRow("E", "空的")])
        #expect(library.roots == ["A", "B", "E"], "siblings by name, numeric prefixes in order")
        #expect(library.treeOrder() == ["A", "A1", "A11", "A2", "B", "E"])
        #expect(library.folders["A11"]?.path == "01_强化学习/离线 RL/基准")
        #expect(library.folders["A1"]?.direct == 1 && library.folders["A1"]?.total == 2)
        #expect(library.folders["A"]?.total == 3 && library.folders["A"]?.direct == 0)
        #expect(library.subtree("A1") == ["A1", "A11"] && library.depth("A11") == 2)
        #expect(library.items(in: .folder("A11")).map(\.id) == ["P2"] && library.rows(expanded: ["A"]).map(\.key) == ["A", "A1", "A2", "B", "E"])
        #expect(library.items.map(\.id) == ["P3", "P2", "P1", "P5"] && library.items.first?.pdfPath != nil)
        #expect(library.items.first { $0.id == "P1" }?.yearText == "2019" && Library.year("Spring 2021") == 2021)
    }

    @Test func namingStamps() {
        #expect(Naming.leaf("learn/神经/01_解码") == "解码" && Naming.leaf("02_") == "02_")
        #expect(Naming.segments("learn/01_音视频交互/99 其他") == ["learn", "音视频交互", "其他"])
        #expect(Naming.trail("01_强化学习/离线 RL") == "强化学习 › 离线 RL")
        #expect(Naming.tint("神经/解码", slots: 6) == Naming.tint("02_神经/编码", slots: 6))
    }
}
