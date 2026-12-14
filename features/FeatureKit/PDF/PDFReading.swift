import AppKit
import Observation
import PDFKit

@MainActor
@Observable
public final class PDFReading {
    public let title: String
    public let toc: [TOCEntry]
    public let pages: Int
    public private(set) var page: Int
    public private(set) var fullScreen = false
    @ObservationIgnored public let stage: any PDFStage
    @ObservationIgnored public var onPage: (Int) -> Void = { _ in }
    @ObservationIgnored public var onClose: () -> Void = {}
    @ObservationIgnored let host: ImmersiveHost

    public init(title: String, document: PDFDocument, stage: any PDFStage, page: Int = 0) {
        self.title = title
        self.stage = stage
        toc = PDFFile.outline(document)
        pages = document.pageCount
        self.page = min(max(page, 0), max(document.pageCount - 1, 0))
        host = ImmersiveHost(content: stage.view)
        host.onFullScreen = { [weak self] value in self?.fullScreen = value }
        stage.go(to: self.page)
        stage.onPage = { [weak self] index in
            guard let self, index != self.page else { return }
            self.page = index
            self.onPage(index)
        }
        stage.onBack = { [weak self] in self?.onClose() }
    }

    var chapterTitle: String? { toc.last { $0.chapter <= page }?.title }

    func start() { stage.go(to: page) }

    func jump(toPage target: Int) {
        let clamped = max(0, min(pages - 1, target))
        if clamped != page { stage.go(to: clamped) }
    }

    public func close(restoreWindow: Bool = true) {
        host.leave(restoreWindow: restoreWindow)
        stage.detach()
    }
}

@MainActor
final class ImmersiveHost: NSView {
    var onFullScreen: (Bool) -> Void = { _ in }
    private var immersed = false
    nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

    init(content: NSView) {
        super.init(frame: .zero)
        content.autoresizingMask = [.width, .height]
        addSubview(content)
    }

    required init?(coder: NSCoder) { nil }

    deinit { clearObservers() }

    override func layout() {
        super.layout()
        subviews.first?.frame = bounds
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        clearObservers()
        guard let window else { return }
        showChrome(false)
        observers = [
            NotificationCenter.default.addObserver(forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onFullScreen(true) }
            },
            NotificationCenter.default.addObserver(forName: NSWindow.willExitFullScreenNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.immersed = false
                    self.showChrome(true)
                    self.onFullScreen(false)
                }
            },
        ]
        let isFull = window.styleMask.contains(.fullScreen)
        onFullScreen(isFull)
        guard window.isVisible, window.alphaValue > 0.5, !isFull else { return }
        immersed = true
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.toggleFullScreen(nil)
    }

    func leave(restoreWindow: Bool) {
        clearObservers()
        showChrome(true)
        if restoreWindow, immersed, let window, window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
        immersed = false
        onFullScreen(false)
    }

    nonisolated private func clearObservers() {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
    }

    func showChrome(_ visible: Bool) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window?.standardWindowButton(kind)?.animator().alphaValue = visible ? 1 : 0
            }
        }
    }
}
