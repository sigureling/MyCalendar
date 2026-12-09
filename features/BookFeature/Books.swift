import AppKit
import SwiftUI
import FeatureKit

@MainActor
public final class Books {
    public static let shared = Books()
    private var brutal = false
    private var window: ModuleWindow?
    private var state: BooksState?

    public func setStyle(brutal: Bool) {
        guard brutal != self.brutal else { return }
        self.brutal = brutal
        state?.theme = BookTheme(brutal: brutal)
    }

    public func show(root: URL) {
        if window == nil {
            let store = BookStore(directory: BookStore.directory(root: root))
            let state = BooksState(brutal: brutal)
            let w = ModuleWindow("书房", size: NSSize(width: 1180, height: 800), dark: false) { [weak self] in
                self?.state?.reading?.close(restoreWindow: false)
                self?.state = nil
                self?.window = nil
            }
            w.collectionBehavior.insert(.fullScreenPrimary)
            w.contentView = NSHostingView(rootView: BooksView(store: store, state: state))
            window = w
            self.state = state
        }
        window?.present()
    }
}
