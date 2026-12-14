import AppKit
import SwiftUI
import FeatureKit

@MainActor
public final class Travel {
    public static let shared = Travel()
    private var window: ModuleWindow?
    private var store: TravelStore?
    private var model: AppModel?
    private var resignObserver: NSObjectProtocol?
    private var clickMonitor: Any?

    public func show(root: URL) {
        if window == nil { open(root: root) }
        window?.present()
    }

    public func stop() {
        PendingEdit.flush()
        store?.saveNow()
    }

    private func open(root: URL) {
        let store = TravelStore(fileURL: TravelStore.fileURL(root: root), log: { DebugLog.log("旅行：\($0)") })
        let model = AppModel(store: store)
        self.model = model
        let w = ModuleWindow("旅行", dark: nil) { [weak self] in self?.close() }
        w.setContentController(RootView().environment(model).environment(store), bridging: [.toolbars, .title])
        window = w
        self.store = store
        store.startWatchingFile()
        clickMonitor = PendingEdit.installClickOutsideMonitor(in: w)
        resignObserver = NotificationCenter.default.addObserver(forName: NSApplication.willResignActiveNotification, object: nil,
                                                                queue: .main) { _ in MainActor.assumeIsolated { PendingEdit.flush() } }
        store.log?("打开：地点=\(store.places.count) 旅行=\(store.trips.count)")
    }

    private func close() {
        model?.closeReading(restoreWindow: false)
        model?.countryLookup.cancel()
        stop()
        store?.stopWatchingFile()
        resignObserver.map(NotificationCenter.default.removeObserver)
        clickMonitor.map(NSEvent.removeMonitor)
        resignObserver = nil
        clickMonitor = nil
        window = nil
        store = nil
        model = nil
        DebugLog.log("旅行：关闭")
    }
}
