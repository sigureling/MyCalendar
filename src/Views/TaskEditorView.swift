import AppKit
import SwiftUI

struct TaskEditorView: NSViewRepresentable {
    @Environment(\.theme) private var theme
    let initialText: String
    let caretLine: Int?
    let target: EditTarget
    let store: DataStore
    var field: EditField = .list
    var fontSize: CGFloat = Theme.planTextSize
    var fontWeight: NSFont.Weight = .regular

    private func applyTheme(_ tv: NSTextView, coordinator: Coordinator) {
        let key = Coordinator.AppliedStyle(style: theme.style, fontSize: fontSize, fontWeight: fontWeight)
        guard coordinator.appliedStyle != key else { return }
        coordinator.appliedStyle = key
        let font = theme.nsFont(size: fontSize, weight: fontWeight)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = target.isDay ? 1 : (field == .list ? 3.5 : 0)
        tv.defaultParagraphStyle = style
        tv.font = font
        tv.textColor = theme.nsText
        tv.insertionPointColor = theme.nsText
        tv.selectedTextAttributes = [.backgroundColor: NSColor(theme.todayFill), .foregroundColor: theme.nsText]
        tv.typingAttributes = [.font: font, .foregroundColor: theme.nsText, .paragraphStyle: style]
        if let storage = tv.textStorage, storage.length > 0 {
            storage.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: storage.length))
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(store: store, target: target, field: field) }

    func makeNSView(context: Context) -> EditorContainerView {
        let container = EditorContainerView()
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.borderType = .noBorder

        let tv = EditorTextView()
        tv.isRichText = false
        tv.allowsUndo = true
        tv.drawsBackground = false
        applyTheme(tv, coordinator: context.coordinator)
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainerInset = NSSize(width: 0, height: 0)
        tv.textContainer?.lineFragmentPadding = 1
        tv.textContainer?.widthTracksTextView = true
        tv.string = initialText
        tv.delegate = context.coordinator

        scroll.documentView = tv
        container.scrollView = scroll
        container.addSubview(scroll)
        context.coordinator.textView = tv

        let pos = Self.caretPosition(for: caretLine, in: initialText)
        tv.setSelectedRange(NSRange(location: pos, length: 0))
        tv.scrollRangeToVisible(NSRange(location: pos, length: 0))

        if store.isEditing(target, field: field) { context.coordinator.registerCommit() }
        return container
    }

    func updateNSView(_ nsView: EditorContainerView, context: Context) {
        guard let tv = context.coordinator.textView else { return }
        applyTheme(tv, coordinator: context.coordinator)
        guard !tv.hasMarkedText(), tv.string != initialText else { return }
        if !store.isEditing(target, field: field) {
            tv.string = initialText
            tv.undoManager?.removeAllActions()
        } else if store.editText == initialText {
            tv.string = initialText
            let end = initialText.utf16.count
            tv.setSelectedRange(NSRange(location: end, length: 0))
            tv.scrollRangeToVisible(NSRange(location: end, length: 0))
            tv.window?.makeFirstResponder(tv)
            context.coordinator.registerCommit()
        }
    }

    static func dismantleNSView(_ nsView: EditorContainerView, coordinator: Coordinator) {
        coordinator.textView?.delegate = nil
    }

    static func caretPosition(for line: Int?, in text: String) -> Int {
        guard let line, line >= 0 else { return text.utf16.count }
        var seen = 0
        for (offset, unit) in text.utf16.enumerated() where unit == 10 {
            if seen == line { return offset }
            seen += 1
        }
        return text.utf16.count
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        struct AppliedStyle: Equatable {
            let style: VisualStyle
            let fontSize: CGFloat
            let fontWeight: NSFont.Weight
        }

        let store: DataStore
        let target: EditTarget
        let field: EditField
        weak var textView: NSTextView?
        var appliedStyle: AppliedStyle?
        private var finished = false

        init(store: DataStore, target: EditTarget, field: EditField) {
            self.store = store
            self.target = target
            self.field = field
        }

        func textDidBeginEditing(_ notification: Notification) {
            if !store.isEditing(target, field: field) {
                store.beginEditing(target, field: field)
            }
            finished = false
            registerCommit()
        }

        func registerCommit() {
            store.registerEditorCommit { [weak self] in self?.forceCommit() }
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard target == .daily,
                  commandSelector == #selector(NSResponder.insertNewline(_:)),
                  !textView.hasMarkedText() else { return false }
            textView.window?.makeFirstResponder(nil)
            return true
        }

        func textDidChange(_ notification: Notification) {
            guard !finished, let text = textView?.string else { return }
            store.draft(target, text: text, field: field)
        }

        func forceCommit() {
            if let tv = textView, let w = tv.window, w.firstResponder === tv {
                w.makeFirstResponder(nil)
            } else {
                finish()
            }
        }

        func textDidEndEditing(_ notification: Notification) { finish() }

        private func finish() {
            guard !finished else { return }
            finished = true
            store.commit(target, text: textView?.string ?? "", field: field)
        }
    }
}

final class EditorContainerView: NSView {
    var scrollView: NSScrollView?

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        scrollView?.frame = bounds
    }
}

final class EditorTextView: NSTextView {
    var editorContainer: NSView {
        sequence(first: self as NSView, next: \.superview).first { $0 is EditorContainerView } ?? self
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let w = window, w.firstResponder !== self {
            w.makeFirstResponder(self)
        }
    }

    override func cancelOperation(_ sender: Any?) { window?.makeFirstResponder(nil) }
}
