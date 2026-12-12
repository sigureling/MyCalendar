import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct ArxivImportTests {
    typealias F = EngineFixtures

    static let answer = """
    <?xml version='1.0' encoding='UTF-8'?>
    <feed xmlns:arxiv="http://arxiv.org/schemas/atom" xmlns="http://www.w3.org/2005/Atom">
      <id>https://arxiv.org/api/fixture</id><title>arXiv Query</title>
      <entry>
        <id>http://arxiv.org/abs/2610.40700v2</id>
        <title>Automatic Construction of
          Strong Simple Baselines</title>
        <summary>  Synthetic abstract,
          spread over lines. </summary>
        <published>2026-10-28T19:46:19Z</published>
        <author><name>Caleb N. Ellington</name></author>
        <author><name>DeepMind</name></author>
        <arxiv:primary_category term="cs.LG"/>
      </entry>
    </feed>
    """

    @Test func idsAndTheAPIAnswer() throws {
        #expect(ArxivPaper.id(from: "arXiv:2610.40700v2") == "2610.40700")
        #expect(ArxivPaper.id(from: "https://arxiv.org/pdf/2610.40700v1") == "2610.40700")
        #expect(ArxivPaper.id(from: "cs/0101001v3") == "cs/0101001")
        #expect(ArxivPaper.id(from: "not an id") == nil)
        let paper = try #require(ArxivPaper.parse(Data(Self.answer.utf8)))
        #expect(paper == ArxivPaper(id: "2610.40700", title: "Automatic Construction of Strong Simple Baselines", authors: ["Caleb N. Ellington", "DeepMind"],
                                    abstract: "Synthetic abstract, spread over lines.", published: "2026-10-28"))
        #expect(paper.fields["arxiv"] == "2610.40700" && paper.fields["title"] == "Automatic Construction of Strong Simple Baselines")
    }

    @Test func eachImportCreatesItsOwnPaper() async throws {
        let asked = Recorded()
        let root = try F.module()
        let db = try LibraryDB(root: root)
        let folder = try F.folder(db, "离线 RL"), other = try F.folder(db, "其他")
        let engine = try F.engine(root) { request in
            asked.add(request.url?.absoluteString ?? "")
            return HTTPResponse(status: 200, body: Data(Self.answer.utf8))
        }
        let created = try await engine.call(.import_arxiv, ["id": "arXiv:2610.40700v2", "folder": .string(folder)])
        #expect(asked.all == ["https://export.arxiv.org/api/query?id_list=2610.40700"])
        _ = try await engine.call(.import_arxiv, ["id": "2610.40700", "folder": .string(other)])
        let library = try F.library(db)
        #expect(library.items.count == 2 && library.items.allSatisfy { $0.arxiv == "2610.40700" })
        #expect(library.items(in: .folder(folder)).map(\.id) == [created["key"].string] && library.items(in: .folder(other)).count == 1)
    }
}
