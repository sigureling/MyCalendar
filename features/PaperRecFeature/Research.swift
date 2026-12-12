import AppKit
import SwiftUI
import FeatureKit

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
    private var notion: NotionPage?
    private var started = false

    public func start(root: URL) {
        guard !started else { return }
        started = true
        client.start(root: root)
    }

    public func stop() { client.stop(); started = false }

    public func setTheme(_ theme: PaperTheme) {
        guard styleState.theme != theme else { return }
        styleState.theme = theme
        window?.setDark(theme.isDark)
        shelf.applyStyle(theme)
    }

    public func show(root: URL) {
        if window == nil {
            let notion = NotionPage()
            self.notion = notion
            let w = ModuleWindow("科研", dark: styleState.theme.isDark) { [weak self] in
                self?.shelf.close()
                self?.notion = nil
                self?.window = nil
            }
            w.setContent(PaperRecView(client: client, notion: notion, shelf: shelf, styleState: styleState))
            window = w
        }
        window?.present()
    }
}
