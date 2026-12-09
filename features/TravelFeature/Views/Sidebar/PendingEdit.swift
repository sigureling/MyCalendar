import AppKit

@MainActor
enum PendingEdit {
    private static var commits: [UUID: () -> Void] = [:]
    private static var frames: [UUID: CGRect] = [:]
    private static var focusTask: Task<Void, Never>?
    static func register(_ id: UUID, _ commit: @escaping () -> Void) { commits[id] = commit }
    static func unregister(_ id: UUID) { commits[id] = nil; frames[id] = nil }
    static func setFrame(_ frame: CGRect, for id: UUID) { frames[id] = frame }
    static func flush() {
        focusTask?.cancel()
        focusTask = nil
        for commit in Array(commits.values) { commit() }
    }
    static func focusSoon(_ focus: @escaping @MainActor () -> Void) {
        focusTask?.cancel()
        focusTask = Task {
            for delay in [0, 50, 100, 150] {
                if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
                guard !Task.isCancelled else { return }
                focus()
            }
        }
    }
    static var isEditing: Bool { !commits.isEmpty }

    static func installClickOutsideMonitor(in target: NSWindow) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak target] event in
            MainActor.assumeIsolated {
                guard isEditing, let window = event.window, window === target, let content = window.contentView,
                      let editor = window.firstResponder as? NSTextView else { return }
                let location = event.locationInWindow
                let topLeft = CGPoint(x: location.x, y: content.bounds.height - location.y)
                let insideBox = frames.values.contains { $0.contains(topLeft) }
                let insideText = editor.visibleRect.insetBy(dx: -10, dy: -8).contains(editor.convert(location, from: nil))
                if !insideBox && !insideText { window.makeFirstResponder(nil) }
            }
            return event
        }
    }
}
