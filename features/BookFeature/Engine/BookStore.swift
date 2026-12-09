import AppKit
import Observation

@MainActor
@Observable
final class BookStore {
    let directory: URL
    private(set) var shelf: ShelfData { didSet { ordered = shelf.ordered } }
    private(set) var ordered: [Book] = []
    var message: String?
    @ObservationIgnored private var covers: [UUID: NSImage?] = [:]
    @ObservationIgnored private let file: ShelfFile

    static func directory(root: URL) -> URL { root.appendingPathComponent("modules/Books", isDirectory: true) }

    init(directory: URL) {
        self.directory = directory
        file = ShelfFile(directory: directory)
        let loaded = file.load()
        shelf = loaded.data
        ordered = loaded.data.ordered
        message = loaded.warning
    }

    func folder(of id: UUID) -> URL { directory.appendingPathComponent(id.uuidString, isDirectory: true) }

    func importBooks(_ urls: [URL]) {
        let accepted = urls.filter { $0.pathExtension.lowercased() == "pdf" }
        let skipped = urls.count - accepted.count
        var failures: [String] = []
        var added = false
        for url in accepted {
            let id = UUID(), folder = folder(of: id)
            do {
                let book = try BookImporter.importBook(url, into: folder, id: id)
                shelf.books.append(book)
                added = true
            } catch {
                failures.append(error.localizedDescription)
            }
        }
        if added, let error = save() { failures.append(error) }
        if skipped > 0 { failures.append("\(skipped) 个文件不是 PDF") }
        message = failures.isEmpty ? nil : failures.joined(separator: "；")
    }

    func remove(_ id: UUID) {
        shelf.books.removeAll { $0.id == id }
        covers.removeValue(forKey: id)
        if let error = save() { message = error }
        try? FileManager.default.removeItem(at: folder(of: id))
    }

    func record(page: Int, for id: UUID) {
        update(id) { $0.page = min(max(page, 0), max($0.pages - 1, 0)) }
    }

    func markOpened(_ id: UUID) {
        update(id) { $0.openedAt = Date() }
    }

    private func update(_ id: UUID, _ change: (inout Book) -> Void) {
        guard let i = shelf.books.firstIndex(where: { $0.id == id }) else { return }
        let before = shelf.books[i]
        change(&shelf.books[i])
        if shelf.books[i] != before, let error = save() { message = error }
    }

    func cover(of book: Book) -> NSImage? {
        if let cached = covers[book.id] { return cached }
        let image = NSImage(contentsOf: BookImporter.cover(folder(of: book.id)))
        covers[book.id] = image
        return image
    }

    private func save() -> String? {
        do { try file.save(shelf); return nil } catch { return "书架保存失败：\(error.localizedDescription)" }
    }
}
