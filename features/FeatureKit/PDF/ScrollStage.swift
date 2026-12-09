import AppKit
import PDFKit

@MainActor
public final class ScrollStage: PDFStage {
    public var view: NSView { pdf }
    public var onPage: (Int) -> Void = { _ in }
    public var onBack: () -> Void = {}
    private let pdf = PDFView()
    nonisolated(unsafe) private var monitor: Any?
    nonisolated(unsafe) private var observer: NSObjectProtocol?

    public init(document: PDFDocument, background: NSColor) {
        pdf.document = document
        pdf.displayMode = .singlePageContinuous
        pdf.displaysPageBreaks = true
        pdf.autoScales = true
        pdf.backgroundColor = background
        observer = NotificationCenter.default.addObserver(forName: .PDFViewPageChanged, object: pdf, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pageChanged() }
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.key(event) ?? false } ? nil : event
        }
    }

    deinit { detach() }

    public func go(to page: Int) {
        guard let target = pdf.document?.page(at: page) else { return }
        pdf.go(to: target)
        pageChanged()
    }

    nonisolated public func detach() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil; observer = nil
    }

    private func pageChanged() {
        guard let document = pdf.document, let page = pdf.currentPage else { return }
        onPage(document.index(for: page))
    }

    private func key(_ event: NSEvent) -> Bool {
        guard let window = pdf.window, event.window === window, window.attachedSheet == nil else { return false }
        let flags = event.modifierFlags.intersection([.command, .control, .option])
        if flags.isEmpty, event.keyCode == 53 {
            if window.childWindows?.contains(where: { $0.isVisible }) == true { return false }
            onBack()
            return true
        }
        guard flags == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case "=", "+": pdf.zoomIn(nil)
        case "-": pdf.zoomOut(nil)
        case "0": pdf.autoScales = true
        default: return false
        }
        return true
    }
}
