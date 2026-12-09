import Foundation

@MainActor
public final class FileWatcher {
    private static let debounce: TimeInterval = 0.25
    private static let retryDelay: TimeInterval = 0.5
    private static let maxArmAttempts = 10

    private let url: URL
    private let onChange: () -> Void
    private var active = false
    private var source: DispatchSourceFileSystemObject?
    private var debounceTask: Task<Void, Never>?
    private var armAttempts = 0

    public init(url: URL, onChange: @escaping () -> Void) {
        self.url = url
        self.onChange = onChange
    }

    deinit {
        debounceTask?.cancel()
        source?.cancel()
    }

    public func start() {
        guard !active else { return }
        active = true
        arm()
    }

    public func rearm() {
        guard active else { return }
        armAttempts = 0
        arm()
    }

    private func arm() {
        source?.cancel()
        source = nil
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            armAttempts += 1
            guard armAttempts <= Self.maxArmAttempts else {
                DebugLog.log("文件监听暂停（\(url.lastPathComponent) 持续缺失），下次写盘时恢复")
                return
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(Self.retryDelay))
                guard let self, self.active, self.source == nil else { return }
                self.arm()
            }
            return
        }
        armAttempts = 0
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .extend, .delete, .rename], queue: .main)
        src.setEventHandler { [weak self, weak src] in
            MainActor.assumeIsolated {
                guard let self else { return }
                let flags = src?.data ?? []
                self.scheduleCheck()
                if flags.contains(.delete) || flags.contains(.rename) { self.arm() }
            }
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    private func scheduleCheck() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.debounce))
            guard !Task.isCancelled else { return }
            self?.onChange()
        }
    }
}
