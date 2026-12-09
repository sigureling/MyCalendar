import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct OnlineTests {
    @Test func sitesSectionsAndOwnership() {
        let arxiv = OnlineSite.arxiv
        #expect(arxiv.home == URL(string: "https://arxiv.org/list/cs.LG/new"))
        #expect(arxiv.section(of: URL(string: "https://arxiv.org/list/cs.CL/new"))?.name == "计算语言学")
        #expect(arxiv.section(of: URL(string: "https://arxiv.org/list/q-bio.NC/new?skip=0&show=2000"))?.code == "q-bio.NC")
        #expect(arxiv.section(of: URL(string: "https://arxiv.org/abs/2610.40700")) == nil, "an abstract page is not a list")
        #expect(arxiv.section(of: URL(string: "https://example.org/list/cs.LG/new")) == nil && arxiv.section(of: nil) == nil)
        #expect(arxiv.importable && !OnlineSite.research.importable)

        let research = OnlineSite.research
        #expect(research.home == URL(string: "https://www.anthropic.com/research") && research.sections.count == 1)
        #expect(research.section(of: URL(string: "https://www.anthropic.com/research/")) != nil, "a trailing slash is the same list")
        #expect(research.section(of: URL(string: "https://www.anthropic.com/research/managed-agents")) == nil, "an article is not a list")
        #expect(research.owns(URL(string: "https://anthropic.com/news")) && !research.owns(URL(string: "https://notanthropic.com/news")))
        #expect(OnlineSite.all.map(\.id) == ["arxiv", "research"])
    }

    @Test func huggingFaceTrendingKeepsTopUpvotedArxivPapers() {
        let json = #"""
        [{"paper": {"id": "2612.00001", "title": "Low", "summary": "a", "publishedAt": "2026-12-06T00:00:00.000Z", "upvotes": 3, "authors": [{"name": "A"}]}},
         {"paper": {"id": "2612.00002", "title": "High\n  vote", "upvotes": 90, "authors": []}},
         {"paper": {"id": "not-an-arxiv-id", "title": "Skip", "upvotes": 500}},
         {"paper": {"id": "2612.00003", "title": "Mid", "upvotes": 12}}]
        """#
        let top = HFPapers.parse(Data(json.utf8), top: 2)
        #expect(top.map(\.id) == ["2612.00002", "2612.00003"])
        #expect(top[0].paper.title == "High vote" && top[0].upvotes == 90)
        #expect(HFPapers.parse(Data(json.utf8)).last?.paper.published == "2026-12-06")
        #expect(HFPapers.parse(Data("oops".utf8)).isEmpty)
    }
}
