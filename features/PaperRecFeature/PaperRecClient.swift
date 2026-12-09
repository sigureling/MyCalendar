import Foundation
import Combine

@MainActor
final class PaperRecClient: ObservableObject {
    @Published var ready = false
    @Published var error: String?
    @Published private(set) var revision = 0
    @Published private(set) var busy: String?

    private var engine: PaperEngine?
    private var opening = false
    private var root: URL?
    private var generation = 0
    private var refreshTask: Task<Void, Never>?
    func start(root: URL) {
        guard engine == nil, !opening else { return }
        opening = true
        self.root = root
        error = nil
        generation += 1
        let current = generation, module = root.appendingPathComponent("modules/PaperRec")
        Task { [weak self] in
            let opened = await Task.detached(priority: .utility) { [weak self] in
                Result { try PaperEngine.live(module: module) { Task { @MainActor in if self?.generation == current { self?.libraryChanged() } } } }
            }.value
            guard let self, current == self.generation, self.engine == nil else { return }
            self.opening = false
            switch opened {
            case .success(let engine): self.engine = engine; self.ready = true
            case .failure(let error): self.error = "论文无法启动：" + error.localizedDescription
            }
        }
    }

    func retry() { guard let root else { return }; stop(); start(root: root) }

    func stop() {
        refreshTask?.cancel(); refreshTask = nil
        generation += 1
        engine = nil; opening = false; ready = false; busy = nil
    }

    func writeClosing(_ operation: PaperOperation, _ body: JSONValue, label: String, close: @escaping () -> Void) {
        Task { if await write(operation, body, label: label) { close() } }
    }

    func call(_ operation: PaperOperation, _ body: JSONValue = [:]) async throws -> JSONValue {
        let current = generation
        guard let engine, ready else { throw PaperError("engine_not_ready", error ?? "论文正在启动") }
        let result = try await engine.call(operation, body)
        guard current == generation else { throw CancellationError() }
        return result
    }

    @discardableResult
    func write(_ operation: PaperOperation, _ body: JSONValue, label: String) async -> Bool {
        guard busy == nil else { return false }
        let current = generation
        busy = label
        error = nil
        defer { if current == generation { busy = nil } }
        do {
            _ = try await call(operation, body)
            return true
        } catch {
            if current == generation { self.error = error.localizedDescription }
            return false
        }
    }

    private func libraryChanged() {
        refreshTask?.cancel()
        refreshTask = Task {
            do { try await Task.sleep(for: .milliseconds(150)); revision += 1 } catch {}
        }
    }
}
