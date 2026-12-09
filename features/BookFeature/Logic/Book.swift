import Foundation

struct Book: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var author: String?
    var pages: Int
    var addedAt: Date
    var openedAt: Date?
    var page: Int?

    var currentPage: Int { page ?? 0 }

    var progress: Double {
        guard let page else { return 0 }
        return Double(page + 1) / Double(pages)
    }
}

struct ShelfData: Codable, Equatable, Sendable {
    var books: [Book] = []

    var ordered: [Book] {
        books.sorted { ($0.openedAt ?? $0.addedAt) > ($1.openedAt ?? $1.addedAt) }
    }
}
