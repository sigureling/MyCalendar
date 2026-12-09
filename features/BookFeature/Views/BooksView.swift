import SwiftUI
import FeatureKit

@MainActor
@Observable
final class BooksState {
    var theme: BookTheme { didSet { (reading?.stage as? PDFDriver)?.stage.theme = theme } }
    var reading: PDFReading?
    init(brutal: Bool) { theme = BookTheme(brutal: brutal) }

    func open(_ book: Book, store: BookStore) throws {
        let document = try PDFFile.open(BookImporter.pdf(store.folder(of: book.id)))
        let reading = PDFReading(title: book.title, document: document, stage: PDFDriver(document: document, theme: theme), page: book.currentPage)
        reading.onPage = { index in store.record(page: index, for: book.id) }
        reading.onClose = { [weak self] in
            self?.reading?.close()
            self?.reading = nil
        }
        self.reading?.close(restoreWindow: false)
        store.markOpened(book.id)
        self.reading = reading
    }
}

struct BooksView: View {
    let store: BookStore
    let state: BooksState

    var body: some View {
        let readingID = state.reading.map(ObjectIdentifier.init)
        ZStack {
            if let reading = state.reading {
                PDFReaderView(reading: reading, style: state.theme.reader, back: "书架").id(readingID)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                ShelfView(store: store, theme: state.theme, open: open)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: readingID)
        .frame(minWidth: 720, minHeight: 540).environment(\.colorScheme, .light)
    }

    private func open(_ book: Book) {
        do {
            try state.open(book, store: store)
        } catch {
            store.message = "《\(book.title)》打不开：\(error.localizedDescription)"
        }
    }
}
