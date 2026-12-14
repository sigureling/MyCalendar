import Foundation

struct FolderMatch: Identifiable, Hashable, Sendable {
    let folderID: String
    let name: String
    let path: String
    let score: Double
    let matchedTerms: [String]
    var id: String { folderID }
}

struct RecommendedPaper: Identifiable, Hashable, Sendable {
    let entry: ArxivEntry
    let score: Double
    let suggestions: [FolderMatch]
    let matchedTerms: [String]
    let inLibrary: Bool

    var id: String { entry.id }
    var paper: ArxivPaper { entry.paper }
}

struct LibraryProfile: Sendable {
    struct FolderVector: Sendable {
        let folder: LibraryFolder
        let nameTerms: Set<String>
        let weights: [String: Double]
        let norm: Double
    }

    let vectors: [FolderVector]
    let globalWeights: [String: Double]

    init(library: Library) {
        var folderTokens: [(LibraryFolder, Set<String>, [String: Double])] = []
        var docFreq: [String: Int] = [:]
        var global: [String: Double] = [:]

        for key in library.treeOrder() {
            guard let folder = library.folders[key] else { continue }
            var weights: [String: Double] = [:]
            let nameTokens = Self.tokens(in: Naming.leaf(folder.name))
            let pathTokens = Self.tokens(in: Naming.trail(folder.path))
            for token in pathTokens { weights[token, default: 0] += 1.5 }
            for token in nameTokens { weights[token, default: 0] += 3.5 }

            for item in library.items(in: .folder(key)) {
                for token in Self.tokens(in: item.title) {
                    weights[token, default: 0] += 1.0
                    global[token, default: 0] += 1.0
                }
            }
            for token in weights.keys {
                docFreq[token, default: 0] += 1
            }
            folderTokens.append((folder, nameTokens, weights))
        }

        let totalFolders = max(1, folderTokens.count)
        let idf = docFreq.mapValues { log(Double(totalFolders + 1) / Double($0 + 1)) + 1.0 }
        self.vectors = folderTokens.map { folder, nameTokens, rawWeights in
            var weighted: [String: Double] = [:]
            var sumSq = 0.0
            for (term, tf) in rawWeights {
                let w = (1.0 + log(max(1.0, tf))) * (idf[term] ?? 1.0)
                weighted[term] = w
                sumSq += w * w
            }
            return FolderVector(folder: folder, nameTerms: nameTokens, weights: weighted, norm: max(1.0, sqrt(sumSq)))
        }

        self.globalWeights = Dictionary(uniqueKeysWithValues: global.map { term, tf in (term, (1.0 + log(max(1.0, tf))) * (idf[term] ?? 1.0))
        })
    }

    func suggestFolders(title: String, authors: [String] = [], excluding excluded: Set<String>, limit: Int) -> [FolderMatch] {
        suggest(titleTerms: Self.tokens(in: title), authorTerms: Self.tokens(in: authors.joined(separator: " ")),
                abstractTerms: [], excluding: excluded, limit: limit)
    }

    private func suggest(titleTerms: Set<String>, authorTerms: Set<String>, abstractTerms: Set<String>, excluding excluded: Set<String>, limit: Int) -> [FolderMatch] {
        var query: [String: Double] = [:]
        for t in abstractTerms { query[t, default: 0] += 0.65 }
        for t in authorTerms { query[t, default: 0] += 1.0 }
        for t in titleTerms { query[t, default: 0] += 2.6 }
        guard !query.isEmpty else { return [] }

        var matches: [FolderMatch] = []
        for vec in vectors where !excluded.contains(vec.folder.id) {
            var score = 0.0
            var hits: [(String, Double)] = []
            for (term, qw) in query {
                guard let fw = vec.weights[term] else { continue }
                let contribution = (qw * fw) / vec.norm
                let nameBonus = vec.nameTerms.contains(term) ? 1.35 : 1.0
                let part = contribution * nameBonus
                score += part
                hits.append((term, part))
            }
            if score >= 0.95 {
                let topHits = hits.sorted { $0.1 > $1.1 }.prefix(4).map(\.0)
                matches.append(FolderMatch(folderID: vec.folder.id, name: Naming.leaf(vec.folder.name), path: Naming.trail(vec.folder.path), score: score,
                    matchedTerms: topHits
                ))
            }
        }
        matches.sort {
            if abs($0.score - $1.score) > 0.001 { return $0.score > $1.score }
            return $0.path < $1.path
        }
        return Array(matches.prefix(limit))
    }

    func rank(_ entries: [ArxivEntry], library: Library) -> [RecommendedPaper] {
        entries.map { entry in
            let titleTerms = Self.tokens(in: entry.paper.title)
            let abstractTerms = Self.tokens(in: entry.paper.abstract)
            let suggestions = suggest(titleTerms: titleTerms, authorTerms: Self.tokens(in: entry.paper.authors.joined(separator: " ")),
                                      abstractTerms: abstractTerms, excluding: [], limit: 3)
            var globalMatches: [(String, Double)] = []
            var globalScore = 0.0
            for term in titleTerms.union(abstractTerms) {
                guard let weight = globalWeights[term] else { continue }
                let value = weight * (titleTerms.contains(term) ? 2.0 : 0.65)
                globalScore += value
                globalMatches.append((term, value))
            }
            let folderScore = suggestions.first?.score ?? 0
            var terms = suggestions.first?.matchedTerms ?? []
            for (term, _) in globalMatches.sorted(by: { $0.1 > $1.1 }) where !terms.contains(term) { terms.append(term) }
            return RecommendedPaper(entry: entry, score: folderScore * 3.2 + min(12.0, globalScore * 0.18), suggestions: suggestions, matchedTerms: Array(terms.prefix(4)),
                inLibrary: library.arxivIDs.contains(entry.id)
            )
        }
        .sorted { lhs, rhs in
            if abs(lhs.score - rhs.score) > 0.05 { return lhs.score > rhs.score }
            return lhs.paper.published > rhs.paper.published
        }
    }

    static func arxivSearchURL(categories: [String], query: String, maxResults: Int = 40) -> URL {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let catClause = categories.isEmpty ? "" : "(" + categories.map { "cat:\($0)" }.joined(separator: " OR ") + ")"
        let escaped = trimmed.replacingOccurrences(of: "\"", with: "")
        let textClause = trimmed.isEmpty ? "" : "(ti:\"\(escaped)\" OR abs:\"\(escaped)\")"
        let searchQuery = [catClause, textClause].filter { !$0.isEmpty }.joined(separator: " AND ")
        return HTTP.url("https://export.arxiv.org/api/query", [("search_query", searchQuery.isEmpty ? "cat:cs.LG" : searchQuery), ("sortBy", "submittedDate"),
            ("sortOrder", "descending"),
            ("max_results", String(maxResults)),
        ])
    }

    nonisolated(unsafe) private static let han = /[\u{4E00}-\u{9FFF}]+/

    static func tokens(in text: String) -> Set<String> {
        let lower = text.lowercased()
        let words = lower.split { !$0.isASCII || !($0.isLetter || $0.isNumber) }
            .map(String.init).filter { $0.count >= 2 && !stopWords.contains($0) }
        var result = Set(words)
        for (a, b) in zip(words, words.dropFirst()) { result.insert(a + " " + b) }
        if lower.unicodeScalars.contains(where: { $0.value >= 0x4E00 && $0.value <= 0x9FFF }) {
            for run in lower.matches(of: han) {
                let chars = Array(run.output)
                guard chars.count >= 2 else { continue }
                if chars.count <= 6 { result.insert(String(chars)) }
                for i in 0..<(chars.count - 1) { result.insert(String(chars[i...i + 1])) }
            }
        }
        return result
    }

    private static let stopWords: Set<String> = ["the", "and", "for", "with", "from", "into", "via", "using", "based", "toward", "towards",
        "beyond", "study", "analysis", "survey", "paper", "approach", "method", "methods", "model",
        "models", "learning", "neural", "deep", "network", "networks", "system", "systems", "data",
        "task", "tasks", "efficient", "effective", "simple", "scalable", "novel", "new", "large",
        "small", "high", "low", "multi", "self", "end", "one", "two", "all", "can", "how", "why",
        "what", "when", "where", "are", "is", "of", "in", "on", "to", "by", "as", "at", "an",
        "it", "its", "we", "our", "this", "that", "their", "these", "those", "than", "over", "under",
        "through", "without", "between", "within", "show", "propose", "proposed", "present", "demonstrate",
        "results", "performance", "training", "trained", "pre", "post", "arxiv", "pdf",
    ]
}
