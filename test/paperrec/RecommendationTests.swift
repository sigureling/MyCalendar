import Foundation
import Testing
@testable import PaperRecFeature

@Suite struct RecommendationTests {
    typealias F = EngineFixtures

    @Test func rankedRecommendationsUseFolderProfile() throws {
        let library = Library(papers: [F.paperRow("A", "Conservative Q-Learning for Offline RL", in: "RL"),
            F.paperRow("B", "Fast Speculative Decoding with Draft Verification", in: "SPEC"),
            F.paperRow("C", "Episodic Memory for Autonomous Agents", in: "MEM"),
            F.paperRow("U1", "Tree-based Speculative Decoding Acceleration"),
            F.paperRow("U2", "Offline RL", in: "GONE"),
        ], folders: [F.folderRow("RL", "Reinforcement Learning"), F.folderRow("SPEC", "Speculative Decoding"),
                     F.folderRow("MEM", "Agent Memory")])
        let profile = LibraryProfile(library: library)

        let feed = """
        <?xml version='1.0' encoding='UTF-8'?>
        <feed xmlns:arxiv="http://arxiv.org/schemas/atom" xmlns="http://www.w3.org/2005/Atom">
          <entry>
            <id>http://arxiv.org/abs/2611.00001v1</id>
            <title>Cooking Recipes with Solar Ovens</title>
            <summary>Thermal analysis of solar cookers.</summary>
            <published>2026-11-02T10:00:00Z</published>
            <author><name>Alice</name></author>
            <arxiv:primary_category term="physics.pop-ph"/>
          </entry>
          <entry>
            <id>http://arxiv.org/abs/2611.00002v1</id>
            <title>Long-Horizon Agent Memory via Episodic Retrieval</title>
            <summary>We improve autonomous agent memory retrieval.</summary>
            <published>2026-11-01T10:00:00Z</published>
            <author><name>Bob</name></author>
            <arxiv:primary_category term="cs.AI"/>
          </entry>
        </feed>
        """
        let ranked = profile.rank(ArxivPaper.parseFeed(Data(feed.utf8)), library: library)
        #expect(ranked.first?.id == "2611.00002", "a matching paper ranks above an unrelated newer one")
        #expect(ranked.first?.suggestions.first?.folderID == "MEM")
    }
}
