import AppKit

@MainActor
final class ResizeGrip: NSView {
    var onEnd: (() -> Void)?

    private static let band: CGFloat = 6
    private var dragEdge: WindowLayout.Edge?
    private var startFrame = CGRect.zero
    private var startMouse = CGPoint.zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        edge(at: convert(point, from: superview)) == nil ? nil : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(NSRect(x: 0, y: 0, width: Self.band, height: bounds.height), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: 0, y: 0, width: bounds.width, height: Self.band), cursor: .resizeUpDown)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, let e = edge(at: convert(event.locationInWindow, from: nil)) else { return }
        dragEdge = e
        startFrame = window.frame
        startMouse = NSEvent.mouseLocation
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let dragEdge else { return }
        let m = NSEvent.mouseLocation
        let delta = CGPoint(x: m.x - startMouse.x, y: m.y - startMouse.y)
        let visible = (window.screen ?? NSScreen.screens.first)?.visibleFrame ?? startFrame
        window.setFrame(WindowLayout.resized(startFrame, grabbing: dragEdge, by: delta, in: visible), display: true)
    }

    override func mouseUp(with event: NSEvent) {
        guard dragEdge != nil else { return }
        dragEdge = nil
        onEnd?()
    }

    private func edge(at p: NSPoint) -> WindowLayout.Edge? {
        switch (p.x < Self.band, p.y < Self.band) {
        case (true, true): .bottomLeft
        case (true, false): .left
        case (false, true): .bottom
        case (false, false): nil
        }
    }
}
