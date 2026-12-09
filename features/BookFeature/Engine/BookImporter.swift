import AppKit
import PDFKit
import FeatureKit

@MainActor
enum BookImporter {
    static func importBook(_ source: URL, into folder: URL, id: UUID) throws -> Book {
        let document = try PDFFile.open(source)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: pdf(folder))
            var book = Book(id: id, title: source.deletingPathExtension().lastPathComponent, pages: document.pageCount, addedAt: Date())
            book.author = PDFFile.attribute(document, .authorAttribute)
            try PDFFile.thumbnailPNG(document, size: NSSize(width: 360, height: 520))?.write(to: cover(folder))
            return book
        } catch {
            try? fm.removeItem(at: folder)
            throw error
        }
    }

    static func pdf(_ folder: URL) -> URL { folder.appendingPathComponent("book.pdf") }

    static func cover(_ folder: URL) -> URL { folder.appendingPathComponent("cover.png") }
}
