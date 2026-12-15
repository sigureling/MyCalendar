import Combine
import FeatureKit
import Foundation

@MainActor
final class DataStore: ObservableObject {

    @Published private(set) var data = CalendarData() {
        didSet { dataRevision &+= 1 }
    }
    private(set) var dataRevision = 0
    @Published private(set) var today: Date = Dates.startOfDay(Date()) {
        willSet { todayKey = Dates.key(newValue) }
    }
    private(set) var todayKey = Dates.key(Date())
    @Published private(set) var editing: EditTarget?
    var editCaretLine: Int? { session?.caretLine }
    var editField: EditField { session?.field ?? .list }
    var editText: String? { session?.text }
    @Published private(set) var navigation = Navigation()
    var isDragging = false
    var keepsEditing = false
    var editingNote = false
    var isEditingToday: Bool { editing?.dayKey == todayKey }
    var isEditing: Bool { editing != nil || editingNote }

    func isEditing(_ target: EditTarget, field: EditField? = nil) -> Bool {
        editing == target && (field == nil || editField == field)
    }

    var displayMonth: Date { navigation.month }
    var slideDirection: Int { navigation.direction }
    var selectedDay: String? { navigation.day }

    private let dataFile: DataFile

    private var history = UndoHistory()
    private var session: EditSession?
    private var pendingCreated: (target: EditTarget, id: UUID, before: CalendarData)?
    private var editorCommit: (() -> Void)?
    private(set) lazy var saver = SavePipeline(file: dataFile, snapshot: { [unowned self] in (data, dataRevision) },
        onExternal: { [unowned self] in try adoptExternal($0) })
    private let dayTimer = OneShotTimer()

    init(root: URL? = nil, previewData: CalendarData? = nil) {
        dataFile = DataFile(root: root ?? (previewData == nil ? DataFile.locateRoot()
            : FileManager.default.temporaryDirectory.appendingPathComponent("mycal-preview-\(UUID())")))
        if let preview = previewData {
            data = preview
            return
        }
        let result = dataFile.load()
        data = result.data
        saver.loaded(result.bytes, revision: dataRevision, needsSave: result.needsSave)
        if result.outcome == .corrupt || result.outcome == .unreadable {
            saver.blockWrites(result.outcome == .unreadable ? "数据文件无法读取，已暂停保存" : "数据文件损坏，已暂停自动保存")
        } else if result.needsSave {
            saver.saveNow()
        }
    }

    @discardableResult func flush() -> Bool { finishEditing(); return saver.saveNow() }

    private func adoptExternal(_ decoded: CalendarData) throws {
        finishEditing()
        let changed = decoded != data
        if changed {
            try saver.keepConflict(data)
            data = decoded
            history.clear()
        }
        saver.adopted(revision: dataRevision)
        if changed { refreshToday() }
    }

    private func armDayTimer(now: Date) {
        dayTimer.schedule(at: Dates.nextMidnight(after: now)) { [weak self] in self?.refreshToday() }
    }

    func refreshToday(now: Date = Dates.now()) {
        let day = Dates.startOfDay(now)
        if day != today {
            finishEditing()
            history.clear()
            today = day
        }
        if !saver.writesBlocked { saver.dailyBackup(dayKey: todayKey) }
        armDayTimer(now: now)
    }

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }

    func undo() { step { $0.undo(current: $1) } }
    func redo() { step { $0.redo(current: $1) } }

    private func step(_ pop: (inout UndoHistory, CalendarData) -> CalendarData?) {
        finishEditing()
        guard let snapshot = pop(&history, data) else { return }
        data = snapshot
        contentChanged()
    }

    private func mutate(_ change: (inout CalendarData) -> Bool) {
        finishEditing()
        var copy = data
        guard change(&copy) else { return }
        history.record(data)
        data = copy
        contentChanged()
    }

    private func contentChanged() {
        saver.unblockWrites()
        saver.saveSoon()
    }

    func setBirthdays(_ people: [Birthday]) { setQuietly(\.birthdays, people) }
    func setReferenceDate(_ date: Date?) { setQuietly(\.settings.referenceDate, date.map(Dates.key)) }
    func setStyle(_ style: VisualStyle) { setQuietly(\.settings.style, style == .standard ? nil : style) }
    func setWindowSize(_ size: CGSize?) {
        setQuietly(\.settings.windowSize, size.map { WindowSize(width: Double($0.width), height: Double($0.height)) })
    }

    private func setQuietly<Value: Equatable>(_ path: WritableKeyPath<CalendarData, Value>, _ value: Value) {
        guard data[keyPath: path] != value else { return }
        data[keyPath: path] = value
        saver.saveSoon()
    }

    func registerEditorCommit(_ commit: @escaping () -> Void) { editorCommit = commit }

    func finishEditing() {
        if let force = editorCommit {
            editorCommit = nil
            force()
        }
        if let session { commit(session.target, text: session.text, field: session.field) }
    }

    func beginEditing(_ target: EditTarget, line: Int? = nil, field: EditField = .list, appendNewLine: Bool = false) {
        guard !isEditing(target, field: field),
              EditSession.accepts(target, field: field, in: data) else { return }
        finishEditing()
        var next = EditSession(target: target, data: data, caretLine: line, field: field)
        if appendNewLine, line == nil, field == .list, !next.text.isEmpty, !next.text.hasSuffix("\n") {
            next.text.append("\n")
        }
        session = next
        editing = target
    }

    func draft(_ target: EditTarget, text: String, field: EditField = .list) {
        guard let current = session, current.target == target, current.field == field else { return }
        session?.text = text
        write(current.tasks(from: text), to: target)
    }

    @discardableResult
    func planTime(start: Int, end: Int, day: String) -> UUID {
        appendAndEdit(.day(day), task: TaskItem(text: TimePrefix.rangeText(start, end)))
    }

    private func appendAndEdit(_ target: EditTarget, task: TaskItem) -> UUID {
        finishEditing()
        let before = data
        data.append(task, to: target, today: todayKey)
        pendingCreated = (target, task.id, before)
        session = EditSession(target: target, data: data, caretLine: nil, field: .title(task.id))
        editing = target
        return task.id
    }

    func commit(_ target: EditTarget, text: String, field: EditField = .list) {
        guard let session, session.target == target, session.field == field else { return }
        self.session = nil
        editing = nil
        keepsEditing = false
        editorCommit = nil
        let pending = pendingCreated
        pendingCreated = nil
        let list = session.tasks(from: text)
        if let pending, pending.target == target, case .title(let id) = field, pending.id == id {
            if EditSession.flatten(text).isEmpty {
                data = pending.before
                return
            }
            history.record(pending.before)
        } else if list != session.snapshot.tasks(for: target) {
            history.record(session.snapshot)
        }
        write(list, to: target)
    }

    private func write(_ list: [TaskItem], to target: EditTarget) {
        guard list != data.tasks(for: target) else { return }
        data.setTasks(list, for: target)
        contentChanged()
    }

    func shiftMonth(by value: Int) { navigate { $0.shiftMonth(by: value) } }
    func goToMonth(_ date: Date) { navigate { $0.goToMonth(date) } }
    func openDay(_ key: String) { navigate { $0.openDay(key) } }
    func showMonth(direction: Int) { navigate { $0.showMonth(direction: direction) } }
    func goToToday() {
        if selectedDay == nil { goToMonth(today) } else { openDay(todayKey) }
    }

    private func navigate(_ change: (inout Navigation) -> Void) {
        finishEditing()
        change(&navigation)
    }

    @discardableResult
    func addTask(_ target: EditTarget, text: String = "", edit: Bool = true) -> UUID {
        let task = TaskItem(text: text)
        if edit && target.usesItemEditing {
            return appendAndEdit(target, task: task)
        }
        mutate { $0.append(task, to: target, today: todayKey); return true }
        return task.id
    }

    func rescheduleTask(day: String, id: UUID, start: Int, end: Int) {
        if var session, session.target == .day(day), session.field == .title(id) {
            session.preservedPrefix = TimePrefix.rangeText(start, end)
            self.session = session
            write(session.tasks(from: session.text), to: session.target)
            return
        }
        mutate { $0.reschedule(id, on: day, start: start, end: end) }
    }

    func removeTask(_ reference: TaskReference) { mutate { $0.removeTask(reference) } }
    func toggle(_ target: EditTarget, id: UUID) { mutate { $0.toggle(id, at: target, today: todayKey) } }
    func setNote(_ text: String, on dayKey: String) { mutate { $0.setNote(text, on: dayKey) } }
    func toggleHabit(_ id: UUID, on dayKey: String) { mutate { $0.toggleHabit(id, on: dayKey, today: todayKey) } }
}
