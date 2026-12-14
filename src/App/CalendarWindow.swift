import AppKit
import Combine
import SwiftUI

final class CalendarWindow: NSWindow {
    weak var store: DataStore?
    private var styleCancellable: AnyCancellable?

    override var canBecomeKey: Bool { true }
    @objc func undo(_ sender: Any?) { store?.undo() }
    @objc func redo(_ sender: Any?) { store?.redo() }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(undo(_:)) { return store?.canUndo ?? false }
        if menuItem.action == #selector(redo(_:)) { return store?.canRedo ?? false }
        return super.validateMenuItem(menuItem)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, store?.keepsEditing != true, let editor = firstResponder as? NSTextView,
           let hit = contentView?.hitTest(event.locationInWindow),
           !hit.isDescendant(of: (editor as? EditorTextView)?.editorContainer ?? editor.enclosingScrollView ?? editor) {
            store?.finishEditing()
            if firstResponder === editor { makeFirstResponder(nil) }
        }
        super.sendEvent(event)
    }

    func applyStyle(_ style: VisualStyle) {
        appearance = NSAppearance(named: Theme.style(style).isDark ? .darkAqua : .aqua)
        invalidateShadow()
    }
}

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

extension CalendarWindow {
    static func make(frame: NSRect, store: DataStore, holidays: HolidayProvider, reminders: TimeBoxReminder,
        environment: EnvironmentProvider,
        onResized: @escaping @MainActor (CGSize) -> Void
    ) -> CalendarWindow {
        let w = CalendarWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.isMovable = false
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = true
        w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        w.collectionBehavior = [.stationary, .ignoresCycle, .fullScreenNone]
        w.animationBehavior = .none
        w.isReleasedWhenClosed = false
        w.store = store

        let root = CalendarRootView(environment: environment).environmentObject(store).environmentObject(holidays)
            .environmentObject(reminders)
        let content = NSView(frame: NSRect(origin: .zero, size: frame.size))
        let hosting = FirstMouseHostingView(rootView: root)
        let grip = ResizeGrip(frame: content.bounds)
        grip.onEnd = { [weak w] in
            guard let w else { return }
            onResized(w.frame.size)
        }
        for view in [hosting, grip] as [NSView] {
            view.frame = content.bounds
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        w.contentView = content
        w.applyStyle(store.data.settings.style ?? .standard)
        w.styleCancellable = store.$data
            .map { $0.settings.style ?? .standard }
            .removeDuplicates().sink { [weak w] style in
                w?.applyStyle(style)
            }
        return w
    }
}
