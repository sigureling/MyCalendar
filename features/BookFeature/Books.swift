import AppKit
import SwiftUI
import FeatureKit

@MainActor
public final class Books {
    private var style: ReaderStyle
    private var window: ModuleWindow?
    private var state: BooksState?

    public init(style: ReaderStyle) { self.style = style }

    public func setStyle(_ style: ReaderStyle) {
        guard style != self.style else { return }
        self.style = style
        state?.theme = BookTheme(reader: style)
        window?.setDark(style.isDark)
    }

    public func show(root: URL) {
        if window == nil {
            let store = BookStore(directory: BookStore.directory(root: root))
            let state = BooksState(style: style)
            let w = ModuleWindow("书房", dark: style.isDark) { [weak self] in
                self?.state?.reading?.close(restoreWindow: false)
                self?.state = nil
                self?.window = nil
            }
            w.setContent(BooksView(store: store, state: state))
            window = w
            self.state = state
        }
        window?.present()
    }
}
