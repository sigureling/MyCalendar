import SwiftUI
import FeatureKit
import AppKit
import PaperRecFeature
import TravelFeature

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = DataStore()
    let holidays = HolidayProvider()
    private let testEnvironment = ProcessInfo.processInfo.environment["MYCAL_TEST_ENVIRONMENT"] == "1"
    private lazy var environment = testEnvironment ? EnvironmentProvider.preview() : EnvironmentProvider()
    private lazy var reminders = TimeBoxReminder(store: store, isCalendarVisible: { [weak self] in self?.window?.isVisible ?? false })

    private var window: CalendarWindow?
    private var preferences: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var gestures: MonthGestures?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        createWindow()
        Task { @MainActor in
            store.refreshToday()
            reminders.refresh()
            store.saver.startWatching()
            holidays.activate()
            if !testEnvironment { environment.start(dayKey: store.todayKey) }
            registerObservers()
            if !testEnvironment { Research.shared.start(root: DataFile.locateRoot()) }
            DebugLog.log("启动完成")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        gestures?.stop()
        Research.shared.stop()
        Travel.shared.stop()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard store.flush() else {
            let alert = NSAlert()
            alert.messageText = "内容尚未保存，已取消退出"
            alert.informativeText = store.saver.failure ?? "请稍后重试。内容仍保留在应用中。"
            alert.runModal()
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        toggleCalendar()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationDidResignActive(_ notification: Notification) { store.flush() }

    func applicationDidBecomeActive(_ notification: Notification) { reminders.clearBadge() }

    private var primaryVisibleFrame: CGRect? { NSScreen.screens.first?.visibleFrame }

    private func createWindow() {
        guard let visible = primaryVisibleFrame else { return }
        let size = store.data.settings.windowSize.map { CGSize(width: $0.width, height: $0.height) }
            ?? WindowLayout.defaultSize(in: visible)
        let w = CalendarWindow.make(frame: WindowLayout.frame(size: size, in: visible), store: store, holidays: holidays,
            reminders: reminders,
            environment: environment
        ) { [weak self] newSize in
            self?.store.setWindowSize(newSize)
        }
        w.orderFrontRegardless()
        window = w
    }

    private func reanchorWindow() {
        guard let w = window, let visible = primaryVisibleFrame else { return }
        w.setFrame(WindowLayout.frame(size: w.frame.size, in: visible), display: true)
    }

    private func toggleCalendar() {
        guard let w = window else { return }
        store.finishEditing()
        if w.isVisible {
            w.orderOut(nil)
        } else {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            reminders.clearBadge()
        }
    }

    private func resetWindowSize() {
        store.setWindowSize(nil)
        guard let w = window, let visible = primaryVisibleFrame else { return }
        w.setFrame(WindowLayout.frame(size: WindowLayout.defaultSize(in: visible), in: visible), display: true)
    }

    @objc func showPreferences(_ sender: Any?) {
        store.finishEditing()
        let actions = PreferencesActions(revealDataFile: { [weak self] in guard let self else { return }
                NSWorkspace.shared.activateFileViewerSelecting([self.store.saver.fileURL])
            },
            resetWindowSize: { [weak self] in self?.resetWindowSize() })
        if preferences == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 500), styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
            w.title = "MyCalendar 设置"
            w.isReleasedWhenClosed = false
            w.center()
            preferences = w
        }
        if preferences?.isVisible != true {
            preferences?.contentView = NSHostingView(rootView: PreferencesView(store: store, actions: actions))
        }
        preferences?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func registerObservers() {
        guard let w = window else { return }

        observe(NSWindow.didResignKeyNotification, object: w) {
            $0.store.flush()
        }

        observe(NSApplication.didChangeScreenParametersNotification) { $0.reanchorWindow() }

        observe(NSWorkspace.didWakeNotification, from: NSWorkspace.shared.notificationCenter) {
            $0.store.refreshToday()
            $0.reminders.refresh()
        }

        observe(NSWorkspace.willSleepNotification, from: NSWorkspace.shared.notificationCenter) {
            $0.store.flush()
        }

        gestures = MonthGestures(window: w, store: store)
        gestures?.start()
    }

    private func observe(_ name: Notification.Name, object: Any? = nil, from center: NotificationCenter = .default,
        _ handler: @escaping @MainActor (AppDelegate) -> Void
    ) {
        observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in MainActor.assumeIsolated {
                guard let self else { return }
                handler(self)
            }
        })
    }
}
