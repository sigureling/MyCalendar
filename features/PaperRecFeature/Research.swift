import AppKit
import SwiftUI
import FeatureKit
import NotesFeature

@MainActor
final class PaperStyleState: ObservableObject {
    @Published var theme = PaperTheme.fallback
}

@MainActor
public final class Research {
    public static let shared = Research()
    let client = PaperRecClient()
    private let shelf = OnlineShelf()
    private let styleState = PaperStyleState()
    private var window: ModuleWindow?
    private var notes: Notes?
    private var started = false

    public func start(root: URL) {
        guard !started else { return }
        started = true
        client.start(root: root)
    }

    public func stop() { notes?.flush(); client.stop(); started = false }

    public func setTheme(_ theme: PaperTheme) {
        guard styleState.theme != theme else { return }
        styleState.theme = theme
        window?.setDark(theme.isDark)
        shelf.applyStyle(theme)
    }

    public func show(root: URL) {
        if window == nil {
            let notes = self.notes ?? Notes(directory: NoteStore.directory(root: root))
            self.notes = notes
            let w = ModuleWindow("科研", size: NSSize(width: 1180, height: 760), minSize: NSSize(width: 900, height: 560), dark: styleState.theme.isDark) { [weak self] in
                self?.shelf.close()
                self?.notes?.flush()
                self?.window = nil
            }
            w.contentView = NSHostingView(rootView: PaperRecView(client: client, notes: notes, shelf: shelf, styleState: styleState))
            window = w
        }
        window?.present()
    }
}
