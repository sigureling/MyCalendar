import AppKit
import FeatureKit
import SwiftUI

@MainActor
final class ModuleAppDelegate: NSObject, NSApplicationDelegate {
    private let title: String
    private let mark: AnyView
    private let showWindow: @MainActor () -> Void
    private let stop: @MainActor () -> Void
    private let setTheme: (@MainActor (VisualStyle) -> Void)?
    private var themeObserver: NSObjectProtocol?

    init(title: String, mark: AnyView, show: @escaping @MainActor () -> Void,
         stop: @escaping @MainActor () -> Void, setTheme: (@MainActor (VisualStyle) -> Void)? = nil) {
        self.title = title
        self.mark = mark
        self.showWindow = show
        self.stop = stop
        self.setTheme = setTheme
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.makeModule(title: title)
        setApplicationIcon()
        if setTheme != nil {
            themeObserver = DistributedNotificationCenter.default().addObserver(
                forName: ModuleApp.themeNotification, object: nil, queue: .main
            ) { [weak self] notification in
                let raw = notification.object as? String
                MainActor.assumeIsolated {
                    guard let self, let raw, let style = VisualStyle(rawValue: raw) else { return }
                    self.setTheme?(style)
                }
            }
        }
        showWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        if let themeObserver { DistributedNotificationCenter.default().removeObserver(themeObserver) }
        stop()
    }

    private func setApplicationIcon() {
        let renderer = ImageRenderer(content: ZStack {
            RoundedRectangle(cornerRadius: 86, style: .continuous).fill(Theme.film.tile)
            mark.frame(width: 288, height: 216)
        }.frame(width: 384, height: 384))
        renderer.scale = 2
        guard let image = renderer.nsImage else { return }
        NSApp.applicationIconImage = image
        NSApp.dockTile.display()
    }
}
