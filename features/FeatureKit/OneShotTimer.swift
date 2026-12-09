import Foundation

@MainActor
public final class OneShotTimer {
    nonisolated(unsafe) private var timer: Timer?

    public init() {}

    deinit { timer?.invalidate() }

    public var isArmed: Bool { timer != nil }

    public func schedule(at date: Date, _ fire: @escaping @MainActor () -> Void) {
        cancel()
        let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.timer = nil
                fire()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func cancel() {
        timer?.invalidate()
        timer = nil
    }
}
