import AppKit
import PDFKit
import FeatureKit

@MainActor
final class PDFDriver: PDFStage {
    let stage: BookStage
    var view: NSView { stage }
    var onPage: (Int) -> Void = { _ in }
    var onBack: () -> Void = {}
    nonisolated(unsafe) private var monitor: Any?
    private var flip: PageFlip?
    private var travel: CGFloat = 0
    private var fired = false
    private var lastWheel = Date.distantPast

    init(document: PDFDocument, theme: BookTheme) {
        stage = BookStage(document: document, theme: theme)
        stage.onLayout = { [weak self] in
            self?.flip?.finish()
            self?.pageChanged()
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel, .leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? false } ? nil : event
        }
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    func go(to index: Int) {
        flip?.finish()
        stage.show(index)
        pageChanged()
    }

    func turn(forward: Bool) {
        flip?.finish()
        let count = stage.document.pageCount
        guard let target = forward ? PageSpread.next(from: stage.current, count: count, twoUp: stage.twoUp)
                                   : PageSpread.previous(from: stage.current, count: count, twoUp: stage.twoUp) else { return }
        let before = stage.visible.map { (image: stage.image($0), rect: $0.rect) }
        stage.show(target)
        let after = stage.visible.map { (image: stage.image($0), rect: $0.rect) }
        flip = PageFlip.turn(host: stage.flipHost, before: before, after: after, forward: forward, tint: stage.theme.paperTint) { [weak self] in
            self?.flip = nil
        }
        pageChanged()
    }

    func detach() {
        flip?.finish()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func pageChanged() {
        guard !stage.visible.isEmpty else { return }
        onPage(stage.current)
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard event.window === stage.window else { return false }
        switch event.type {
        case .scrollWheel: return scroll(event)
        case .keyDown: return key(event)
        case .leftMouseUp: return click(event)
        default: return false
        }
    }

    private var hasModalOverlay: Bool {
        stage.window?.attachedSheet != nil || stage.window?.childWindows?.contains(where: { $0.isVisible }) == true
    }

    private func click(_ event: NSEvent) -> Bool {
        guard event.clickCount == 1, !hasModalOverlay else { return false }
        let pt = stage.convert(event.locationInWindow, from: nil)
        let w = stage.bounds.width, h = stage.bounds.height
        guard pt.y > 72, pt.y < h - 56, w > 100, pt.x < w * 0.28 || pt.x > w * 0.72 else { return false }
        turn(forward: pt.x > w * 0.72)
        return true
    }

    private func scroll(_ event: NSEvent) -> Bool {
        guard event.momentumPhase.isEmpty else { return true }
        let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
        if event.phase.isEmpty {
            guard delta != 0, Date().timeIntervalSince(lastWheel) > 0.3 else { return true }
            lastWheel = Date()
            turn(forward: delta < 0)
            return true
        }
        if event.phase.contains(.began) { travel = 0; fired = false }
        travel += delta
        if !fired, abs(travel) > 30 { fired = true; turn(forward: travel < 0) }
        return true
    }

    private func key(_ event: NSEvent) -> Bool {
        guard stage.window?.attachedSheet == nil,
              event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return false }
        switch event.keyCode {
        case 124, 125, 121: turn(forward: true)
        case 123, 126, 116: turn(forward: false)
        case 49: turn(forward: !event.modifierFlags.contains(.shift))
        case 53:
            if hasModalOverlay { return false }
            onBack()
        default: return false
        }
        return true
    }
}
