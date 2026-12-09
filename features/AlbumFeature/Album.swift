import AppKit
import SwiftUI
import FeatureKit

@MainActor
public final class Album {
    public static let shared = Album()
    private var window: ModuleWindow?

    public func show() {
        if window == nil {
            let model = AlbumModel(root: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures", isDirectory: true))
            let w = ModuleWindow("暗房", size: NSSize(width: 1080, height: 720), minSize: NSSize(width: 900, height: 520),
                                 dark: true) { [weak self] in self?.window = nil }
            w.contentView = NSHostingView(rootView: AlbumView(model: model))
            w.onBecomeKey = { model.refresh() }
            w.onKeyEquivalent = { event in
                guard event.modifierFlags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased() else { return false }
                if event.keyCode == 51 { if !event.isARepeat { model.trash(event.window?.firstResponder is NSTableView ? model.shelfItem : model.picked) }; return true }
                switch key {
                case "c": model.copyPicked()
                case "z": model.undo()
                case "a": model.selection = Set(model.visible.map(\.url))
                default: return false
                }
                return true
            }
            window = w
        }
        window?.present()
    }
}
