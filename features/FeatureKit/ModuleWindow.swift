import AppKit

@MainActor
public final class ModuleWindow: NSWindow {
    public var onBecomeKey: (() -> Void)?
    public var onKeyEquivalent: (@MainActor (NSEvent) -> Bool)?
    private var onClose: (() -> Void)?

    public init(_ title: String, size: NSSize, minSize: NSSize = .zero, dark: Bool?, onClose: @escaping () -> Void) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        self.title = title
        self.minSize = minSize
        self.onClose = onClose
        isReleasedWhenClosed = false
        if let dark { setDark(dark) }
        titlebarAppearsTransparent = dark != nil
        titleVisibility = dark == nil ? .visible : .hidden
        center()
    }

    public func setDark(_ dark: Bool) { appearance = NSAppearance(named: dark ? .darkAqua : .aqua) }

    public func present() {
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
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
}
