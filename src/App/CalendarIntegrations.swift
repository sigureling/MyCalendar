import AppKit
import SwiftUI
import AlbumFeature
import BookFeature
import PaperRecFeature
import TravelFeature

@MainActor
enum CalendarIntegrations {
    static func dockItems(style: VisualStyle) -> [DockItem] {
        [
            DockItem(id: ModuleApp.travel.rawValue, title: ModuleApp.travel.title, icon: AnyView(TravelMark()),
                     open: { ModuleApp.travel.launch(style: style) }),
            DockItem(id: ModuleApp.album.rawValue, title: ModuleApp.album.title, icon: AnyView(AlbumMark()),
                     open: { ModuleApp.album.launch(style: style) }),
            DockItem(id: ModuleApp.books.rawValue, title: ModuleApp.books.title, icon: AnyView(BookMark()),
                     open: { ModuleApp.books.launch(style: style) }),
            DockItem(id: ModuleApp.research.rawValue, title: ModuleApp.research.title, icon: AnyView(ResearchMark()),
                     open: { ModuleApp.research.launch(style: style) }),
        ]
    }

    static func setTheme(_ theme: Theme) {
        ModuleApp.postTheme(theme.style)
    }

    static func runModuleApp(_ module: ModuleApp, root: URL) {
        let style = ModuleApp.style(in: CommandLine.arguments)
            ?? DataFile(root: root).load(readOnly: true).data.settings.style
            ?? .standard
        let paper = Theme.style(style).paperTheme
        let delegate: ModuleAppDelegate
        switch module {
        case .travel:
            delegate = ModuleAppDelegate(title: module.title, mark: AnyView(TravelMark()),
                show: { Travel.shared.show(root: root) }, stop: { Travel.shared.stop() })
        case .album:
            delegate = ModuleAppDelegate(title: module.title, mark: AnyView(AlbumMark()),
                show: { Album.shared.show() }, stop: {})
        case .books:
            let books = Books(style: paper.reader)
            delegate = ModuleAppDelegate(title: module.title, mark: AnyView(BookMark()),
                show: { books.show(root: root) }, stop: {},
                setTheme: { books.setStyle(Theme.style($0).paperTheme.reader) })
        case .research:
            Research.shared.setTheme(paper)
            delegate = ModuleAppDelegate(title: module.title, mark: AnyView(ResearchMark()),
                show: {
                    Research.shared.start(root: root)
                    Research.shared.show()
                },
                stop: { Research.shared.stop() },
                setTheme: { Research.shared.setTheme(Theme.style($0).paperTheme) })
        }
        let app = NSApplication.shared
        app.delegate = delegate
        retainedModuleDelegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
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
