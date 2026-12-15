import SwiftUI
import AlbumFeature
import BookFeature
import PaperRecFeature
import TravelFeature

@MainActor
enum CalendarIntegrations {
    private static let books = Books(style: Theme.film.paperTheme.reader)

    static let dockItems = [
        DockItem(id: "travel", title: "旅行", icon: AnyView(TravelMark()), open: { Travel.shared.show(root: DataFile.locateRoot()) }),
        DockItem(id: "album", title: "暗房", icon: AnyView(AlbumMark()), open: Album.shared.show),
        DockItem(id: "books", title: "书房", icon: AnyView(BookMark()), open: { books.show(root: DataFile.locateRoot()) }),
        DockItem(id: "research", title: "科研", icon: AnyView(ResearchMark()), open: { Research.shared.show() }),
    ]

    static func setTheme(_ theme: Theme) {
        let paper = theme.paperTheme
        Research.shared.setTheme(paper)
        books.setStyle(paper.reader)
    }
}

extension Theme {
    var paperTheme: PaperTheme {
        PaperTheme(isDark: isDark, paperColor: NSColor(card), cardColor: NSColor(tile), shelfColor: NSColor(outMonthTile),
                   inkColor: nsText, accentColor: NSColor(accent), sealColor: NSColor(railMorning),
                   radius: corner(6), cardRadius: corner(8), borderWidth: sharp ? 1.25 : 1,
                   shadowOpacity: sharp ? 0.48 : 0.10, shadowRadius: corner(4), shadowOffset: shadowOffset)
    }
}
