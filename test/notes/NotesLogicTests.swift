import Foundation
import Testing
@testable import NotesFeature

@Suite struct NotesLogicTests {
    @Test func markdownRoundTripsEveryBlock() {
        let text = """
        # 实验 12

        温度 **37** _°C_，见 [论文](https://arxiv.org/abs/1) ~~旧~~ <u>重点</u> `pH` 行一<br>行二

        \\# 不是标题

        - 步骤一
            - 子步骤
        1. 离心
        2. 洗涤
        - [x] 配液
        - [ ] 测量

        > 引用

        <aside>💡 注意避光</aside>

        <details><summary>原始数据</summary>

        ```python
        x = 1

        print(x)
        ```

        </details>

        <details open><summary>展开</summary>

        正文

        </details>

        ---

        ![](../assets/a.png)

        [protocol.pdf](../assets/p.pdf)

        [子页](实验 12/子页.md)

        | 组 | 值\\|单位 |
        | --- | --- |
        | A | **1** |

        <br>
        """ + "\n"
        let blocks = Markdown.parse(text)
        #expect(blocks.map(\.kind).count == 18)
        #expect(blocks[1].text.runs.contains(Run("37", marks: [.bold])))
        #expect(blocks[1].text.plain.contains("\u{2028}"))
        #expect(blocks[2].kind == .paragraph && blocks[2].text.plain == "# 不是标题")
        #expect(blocks[3].children.first?.kind == .bullet)
        #expect(blocks[10].kind == .toggle(open: false) && blocks[10].children.first?.text.plain == "x = 1\n\nprint(x)")
        #expect(blocks[14].kind == .pdf("../assets/p.pdf") && blocks[15].kind == .page("实验 12/子页.md"))
        if case .table(let rows) = blocks[16].kind { #expect(rows.count == 2 && rows[0][1].plain == "值|单位") } else { Issue.record("表格") }
        #expect(Markdown.serialize(blocks) == text)
        #expect(Markdown.parse(Markdown.serialize(blocks)) == blocks)
    }

    @Test func shortcutsConvertPrefixesAndInlineMarks() {
        #expect(Shortcuts.block("## ") == .heading(2))
        #expect(Shortcuts.block("12. ") == .numbered)
        #expect(Shortcuts.block("[] ") == .todo(false))
        #expect(Shortcuts.block("> ") == .toggle(open: true))
        #expect(Shortcuts.block("hello ") == nil)
        #expect(Shortcuts.inline("a **bold**", caret: 10) == .init(whole: NSRange(location: 2, length: 8), inner: NSRange(location: 4, length: 4), mark: .bold))
        #expect(Shortcuts.inline("x `c`", caret: 5)?.mark == .code)
        #expect(Shortcuts.inline("x * y*", caret: 6) == nil)
    }

    @Test func pageTreeOrdersAndLinksFollowMoves() {
        let tree = PageTree(files: ["B.md", "A.md", "A/x.md", "A/y.md"], order: ["": ["B", "A"], "A": ["y"]])
        #expect(tree.kids("") == ["B", "A"] && tree.kids("A") == ["A/y", "A/x"])
        #expect(tree.rows(expanded: ["A"]).map(\.path) == ["B", "A", "A/y", "A/x"])
        #expect(PageTree.unique("A", among: ["A", "A 2"]) == "A 3" && PageTree.sanitize(" a/b. ") == "a-b")
        let moved = PageLinks.retarget("[x](A/x.md) ![](../assets/i.png) [w](https://e.com/a.md)",
                                       file: "pages/A.md", to: "pages/B/A.md", moving: "pages/A", to: "pages/B/A")
        #expect(moved == "[x](A/x.md) ![](../../assets/i.png) [w](https://e.com/a.md)")
        let parent = PageLinks.retarget("[A](A.md)", file: "pages/B.md", to: "pages/B.md", moving: "pages/A", to: "pages/B/A")
        #expect(parent == "[A](B/A.md)")
    }
}
