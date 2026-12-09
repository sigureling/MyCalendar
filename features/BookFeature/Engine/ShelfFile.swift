import Foundation
import FeatureKit

struct ShelfFile {
    let url: URL

    init(directory: URL) {
        url = directory.appendingPathComponent("shelf.json")
    }

    func load() -> (data: ShelfData, warning: String?) {
        guard let raw = try? Data(contentsOf: url) else { return (ShelfData(), nil) }
        if let data = try? Self.decoder.decode(ShelfData.self, from: raw), Self.valid(data) { return (data, nil) }
        let aside = try? CorruptFile.quarantine(url)
        let name = aside?.lastPathComponent ?? url.lastPathComponent
        return (ShelfData(), "书架记录损坏，已另存为 \(name)")
    }

    private static func valid(_ data: ShelfData) -> Bool {
        Set(data.books.map(\.id)).count == data.books.count
            && data.books.allSatisfy { book in book.pages > 0 && (book.page.map { (0..<book.pages).contains($0) } ?? true) }
    }

    func save(_ data: ShelfData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(data).write(to: url, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
