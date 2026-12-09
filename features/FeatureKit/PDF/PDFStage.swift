import AppKit

@MainActor
public protocol PDFStage: AnyObject {
    var view: NSView { get }
    var onPage: (Int) -> Void { get set }
    var onBack: () -> Void { get set }
    func go(to page: Int)
    func detach()
}
