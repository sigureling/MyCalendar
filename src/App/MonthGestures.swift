import AppKit

@MainActor
final class MonthGestures {
    private let store: DataStore
    private weak var window: NSWindow?
    private var swipe = SwipeSwitch()
    private var dragStart: CGPoint?
    private var monitors: [Any] = []

    init(window: NSWindow, store: DataStore) {
        self.window = window
        self.store = store
    }

    func start() {
        guard monitors.isEmpty else { return }
        monitors = [NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                MainActor.assumeIsolated { [weak self] in self?.handleScroll(event) }
                return event
            },
            NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
                MainActor.assumeIsolated { [weak self] in self?.handleMouse(event) }
                return event
            },
        ].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    private var enabled: Bool { !store.isEditing && !store.isDragging }

    private func handleScroll(_ event: NSEvent) {
        guard let window, event.window === window, enabled else { return }
        apply(swipe.handle(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY,
                           phase: Self.phase(event.phase), momentumPhase: Self.phase(event.momentumPhase)))
    }

    private func handleMouse(_ event: NSEvent) {
        guard let window, event.window === window else { dragStart = nil; return }
        switch event.type {
        case .leftMouseDown:
            let point = event.locationInWindow
            let hit = window.contentView?.hitTest(point)
            let blocked = hit is ResizeGrip || hit is NSTextView || !enabled
            dragStart = blocked ? nil : point
        case .leftMouseUp:
            guard enabled, let start = dragStart else { dragStart = nil; return }
            dragStart = nil
            apply(swipe.drag(dx: event.locationInWindow.x - start.x, dy: event.locationInWindow.y - start.y))
        default:
            break
        }
    }

    private static func phase(_ raw: NSEvent.Phase) -> GesturePhase {
        GesturePhase(rawValue: raw.rawValue).intersection(.known)
    }

    private func apply(_ action: SwipeSwitch.Action) {
        let inDay = store.selectedDay != nil
        switch action {
        case .prevMonth: inDay ? store.showMonth(direction: -1) : store.shiftMonth(by: -1)
        case .nextMonth: inDay ? store.showMonth(direction: 1) : store.shiftMonth(by: 1)
        case .none: break
        }
    }
}
