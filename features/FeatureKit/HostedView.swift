import SwiftUI

public struct HostedView: NSViewRepresentable {
    let view: NSView
    public init(view: NSView) { self.view = view }
    public func makeNSView(context: Context) -> NSView { view }
    public func updateNSView(_ nsView: NSView, context: Context) {}
}
