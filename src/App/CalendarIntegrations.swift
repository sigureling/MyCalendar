import SwiftUI
import AlbumFeature
import BookFeature
import PaperRecFeature
import TravelFeature

@MainActor
enum CalendarIntegrations {
    static let dockItems = [
        DockItem(id: "travel", title: "旅行", icon: AnyView(TravelMark()), open: { Travel.shared.show(root: DataFile.locateRoot()) }),
        DockItem(id: "album", title: "暗房", icon: AnyView(AlbumMark()), open: Album.shared.show),
        DockItem(id: "books", title: "书房", icon: AnyView(BookMark()), open: { Books.shared.show(root: DataFile.locateRoot()) }),
        DockItem(id: "research", title: "科研", icon: AnyView(ResearchMark()), open: { Research.shared.show(root: DataFile.locateRoot()) }),
    ]

    static func setTheme(_ style: VisualStyle) {
        Research.shared.setTheme(style.paperTheme)
        Books.shared.setStyle(brutal: style == .brutal)
    }
}

extension VisualStyle {
    var paperTheme: PaperTheme {
        switch self {
        case .film: .film
        case .brutal: .brutal
        }
    }
}
