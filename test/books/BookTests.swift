import AppKit
import PDFKit
import Testing
@testable import BookFeature
@testable import FeatureKit

@MainActor
@Suite struct BookTests {
    private func tempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mycal-books-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func samplePDF(_ name: String, pages: Int, in folder: URL) throws -> URL {
        let url = folder.appendingPathComponent(name)
        let sample = PDFDocument()
        for i in 0..<pages {
            sample.insert(try #require(PDFPage(image: NSImage(size: NSSize(width: 60, height: 80), flipped: false) { _ in true })), at: i)
        }
        #expect(sample.write(to: url))
        return url
    }

    @Test func readerResumesSavedPageAndRecordsTurns() throws {
        let temp = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }
        let store = BookStore(directory: temp.appendingPathComponent("shelf"))
        store.importBooks([try samplePDF("四页.pdf", pages: 4, in: temp)])
        let id = try #require(store.shelf.books.first?.id)
        store.record(page: 1, for: id)

        let reopened = BookStore(directory: store.directory)
        let state = BooksState(style: ReaderStyle(ink: .black, accent: .red, paper: .white, wall: .white, isDark: false))
        try state.open(try #require(reopened.shelf.books.first), store: reopened)
        let session = try #require(state.reading)
        let driver = try #require(session.stage as? PDFDriver)
        let window = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: 1100, height: 320), styleMask: [.titled], backing: .buffered, defer: false)
        driver.stage.frame = NSRect(x: 0, y: 0, width: 1100, height: 320)
        window.contentView = driver.stage
        driver.stage.layout()
        session.start()
        #expect(session.page == 1 && driver.stage.twoUp && reopened.shelf.books.first?.page == 1)
        state.theme = BookTheme(reader: ReaderStyle(ink: .white, accent: .orange, paper: .black, wall: .black, isDark: true))
        #expect(driver.stage.theme.reader.isDark && driver.stage.theme.paperTint == .white)
        driver.turn(forward: true)
        #expect(session.page == 3 && BookStore(directory: store.directory).shelf.books.first?.page == 3)
        session.close()
    }

    @Test func shelfImportsOrdersRemovesAndIsolatesCorruptFile() throws {
        let temp = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }
        let store = BookStore(directory: temp.appendingPathComponent("shelf"))
        store.importBooks([try samplePDF("样张.pdf", pages: 1, in: temp), temp.appendingPathComponent("x.txt")])
        let book = try #require(store.shelf.books.first)
        #expect(store.shelf.books.count == 1 && store.message != nil && book.title == "样张")

        let older = Book(id: UUID(), title: "旧", pages: 10, addedAt: Date(timeIntervalSince1970: 100), openedAt: Date(timeIntervalSince1970: 200))
        let newer = Book(id: UUID(), title: "新", pages: 10, addedAt: Date(timeIntervalSince1970: 50), openedAt: Date(timeIntervalSince1970: 300))
        #expect(ShelfData(books: [older, newer]).ordered.map(\.title) == ["新", "旧"])

        store.remove(book.id)
        #expect(!FileManager.default.fileExists(atPath: store.folder(of: book.id).path))
        try Data("{".utf8).write(to: store.directory.appendingPathComponent("shelf.json"))
        let broken = BookStore(directory: store.directory)
        #expect(broken.shelf.books.isEmpty && broken.message != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.directory.path).contains { $0.hasPrefix("shelf.corrupt-") })
    }
}
