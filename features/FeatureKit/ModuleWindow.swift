import AppKit
import SwiftUI

@MainActor
public final class ModuleWindow: NSWindow {
    public static let defaultSize = NSSize(width: 1180, height: 760)
    public static let defaultMinSize = NSSize(width: 900, height: 580)

    public var onBecomeKey: (() -> Void)?
    public var onKeyEquivalent: (@MainActor (NSEvent) -> Bool)?
    private var onClose: (() -> Void)?
    private let coordinator: WindowCoordinator

    public init(_ title: String, size: NSSize = defaultSize, minSize: NSSize = defaultMinSize, dark: Bool?, onClose: @escaping () -> Void) {
        let effectiveMin = NSSize(width: min(minSize.width, size.width), height: min(minSize.height, size.height))
        let storageKey = Self.storageKey(for: title)
        let saved = storageKey.flatMap(Self.loadFrame)
        let screen = NSScreen.main ?? NSScreen.screens.first
        let initial = screen.map { Self.fittedFrame(saved: saved, defaultSize: size, minSize: effectiveMin, visible: $0.visibleFrame) }
            ?? NSRect(origin: .zero, size: size)

        self.coordinator = WindowCoordinator(storageKey: storageKey)
        super.init(contentRect: initial, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        self.title = title
        self.minSize = effectiveMin
        self.contentMinSize = effectiveMin
        self.onClose = onClose
        isReleasedWhenClosed = false
        collectionBehavior.insert(.fullScreenPrimary)
        if let dark { setDark(dark) }
        titlebarAppearsTransparent = dark != nil
        titleVisibility = dark == nil ? .visible : .hidden
        delegate = coordinator
        setFrame(initial, display: false)
        if screen == nil { center() }
    }

    public static func fittedFrame(saved: NSRect?, defaultSize: NSSize = defaultSize, minSize: NSSize = defaultMinSize, visible: NSRect) -> NSRect {
        let minW = min(minSize.width, visible.width)
        let minH = min(minSize.height, visible.height)
        if let saved, saved.width > 0, saved.height > 0 {
            let width = min(max(saved.width, minW), visible.width)
            let height = min(max(saved.height, minH), visible.height)
            let x = min(max(saved.origin.x, visible.minX), visible.maxX - width)
            let y = min(max(saved.origin.y, visible.minY), visible.maxY - height)
            return NSRect(x: round(x), y: round(y), width: round(width), height: round(height))
        }
        let maxW = max(minW, visible.width - 48)
        let maxH = max(minH, visible.height - 48)
        let width = min(max(defaultSize.width, minW), maxW)
        let height = min(max(defaultSize.height, minH), maxH)
        let x = visible.minX + (visible.width - width) / 2
        let y = visible.minY + (visible.height - height) / 2
        return NSRect(x: round(x), y: round(y), width: round(width), height: round(height))
    }

    public func setContent<Content: View>(_ rootView: Content) {
        let host = NSHostingView(rootView: rootView)
        host.sizingOptions = []
        contentView = host
    }

    public func setContentController<Content: View>(_ rootView: Content, bridging: NSHostingSceneBridgingOptions = []) {
        let savedFrame = frame
        let host = NSHostingController(rootView: rootView)
        host.sizingOptions = []
        host.sceneBridgingOptions = bridging
        contentViewController = host
        setFrame(savedFrame, display: false)
    }

    public func setDark(_ dark: Bool) { appearance = NSAppearance(named: dark ? .darkAqua : .aqua) }

    public func present() {
        if isMiniaturized { deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }

    public override func becomeKey() {
        super.becomeKey()
        onBecomeKey?()
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if !(firstResponder is NSText), onKeyEquivalent?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }

    public override func close() {
        withExtendedLifetime(self) {
            coordinator.save(self)
            delegate = nil
            onBecomeKey = nil
            onKeyEquivalent = nil
            let action = onClose
            onClose = nil
            action?()
            super.close()
            contentViewController = nil
            contentView = nil
        }
    }

    private static let isTestProcess: Bool = {
        let info = ProcessInfo.processInfo
        return info.environment["MYCAL_TEST_ENVIRONMENT"] != nil
            || info.processName.contains("testing-helper")
            || info.processName.contains("xctest")
    }()

    private static func storageKey(for title: String) -> String? {
        guard !title.isEmpty, !isTestProcess else { return nil }
        return "ModuleWindow.frame." + title
    }

    private static func loadFrame(forKey key: String) -> NSRect? {
        guard let raw = UserDefaults.standard.string(forKey: key) else { return nil }
        let rect = NSRectFromString(raw)
        return rect.width > 0 && rect.height > 0 ? rect : nil
    }
}

@MainActor
private final class WindowCoordinator: NSObject, NSWindowDelegate {
    private let storageKey: String?
    private var transitioningFullScreen = false
    private var lastSaved: String?

    init(storageKey: String?) {
        self.storageKey = storageKey
    }

    func windowWillUseStandardFrame(_ window: NSWindow, defaultFrame newFrame: NSRect) -> NSRect {
        window.screen?.visibleFrame ?? newFrame
    }

    func windowWillEnterFullScreen(_ notification: Notification) { transitioningFullScreen = true }
    func windowDidEnterFullScreen(_ notification: Notification) { transitioningFullScreen = false }
    func windowWillExitFullScreen(_ notification: Notification) { transitioningFullScreen = true }
    func windowDidExitFullScreen(_ notification: Notification) { transitioningFullScreen = false }

    func windowDidEndLiveResize(_ notification: Notification) {
        if let window = notification.object as? NSWindow { save(window) }
    }

    func windowDidResize(_ notification: Notification) {
        if let window = notification.object as? NSWindow, !window.inLiveResize { save(window) }
    }

    func windowDidMove(_ notification: Notification) {
        if let window = notification.object as? NSWindow { save(window) }
    }

    func save(_ window: NSWindow) {
        guard let storageKey, window.isVisible, !transitioningFullScreen,
              !window.styleMask.contains(.fullScreen), !window.isMiniaturized else { return }
        let frame = NSStringFromRect(window.frame)
        guard frame != lastSaved else { return }
        lastSaved = frame
        UserDefaults.standard.set(frame, forKey: storageKey)
    }
}
