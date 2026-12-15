import Foundation
import Testing
@testable import MyCalCore

@Suite @MainActor struct CoreTests {

    @Test func moduleAppsUseOwnBundlesAndRoot() {
        #expect(ModuleApp.allCases.map(\.title) == ["旅行", "暗房", "书房", "科研"])
        #expect(ModuleApp.allCases.map(\.bundleName) == ["Travel", "Album", "Books", "Research"])
        #expect(ModuleApp.allCases.map(\.bundleIdentifier) == [
            "com.xiaoqinfan.mycalendar.travel", "com.xiaoqinfan.mycalendar.album",
            "com.xiaoqinfan.mycalendar.books", "com.xiaoqinfan.mycalendar.research",
        ])
        #expect(ModuleApp.style(in: ["--style", "night"]) == .night)
        #expect(ModuleApp.style(in: []) == nil)
        let root = "/example/MyCalendar"
        #expect(DataFile.root(forBundleURL: URL(fileURLWithPath: "\(root)/MyCalendar.app")).path == root)
        #expect(DataFile.root(forBundleURL: URL(fileURLWithPath: "\(root)/MyCalendar.app/Contents/Applications/Research.app")).path == root)
    }

    @Test func reconcileLines() {
        let a = TaskItem(text: "a", done: true)
        let b = TaskItem(text: "b")
        let result = Reconcile.tasks(fromText: "a\nc\n\nb改\n", matching: [a, b])
        #expect(result.count == 3)
        #expect(result[0].id == a.id && result[0].done)
        #expect(result[1].text == "c" && !result[1].done)
        #expect(result[2].text == "b改" && !result[2].done)
        #expect(Reconcile.tasks(fromText: "  \n\n", matching: [a]).isEmpty)
        let duplicates = Reconcile.tasks(fromText: "a\r\n a \r\n", matching: [a])
        #expect(duplicates.count == 2 && duplicates[0].id == a.id)
        #expect(Reconcile.text(from: [a, b]) == "a\nb")
    }

    @Test func habitMarks() {
        let today = testDate("2026-10-13")
        let id = testHabitID("跑步")
        let history = ["2026-10-08": [id.uuidString],
                       "2026-10-12": [id.uuidString],
                       "2026-10-13": [id.uuidString]]
        let rows = PlanStats.rows(history: history,
                                  daily: [TaskItem(id: id, text: "跑步", created: "2026-10-08")],
                                  today: today)
        #expect(rows.count == 1)
        #expect(rows[0].past == [false, true, false, false, false, true], "缺记录不标红")
        #expect(rows[0].done && rows[0].streak == 2 && rows[0].yesterdayEditable)
        #expect(PlanStats.rows(history: [:], daily: [], today: today).isEmpty)

        let same = TaskItem(text: "跑步", created: "2026-10-08")
        let rows2 = PlanStats.rows(history: history,
                                   daily: [TaskItem(id: id, text: "跑步", created: "2026-10-08"), same],
                                   today: today)
        #expect(rows2.map { $0.past.last } == [true, false], "同名不是同一条")
        #expect(rows2[1].yesterdayEditable && rows2[1].streak == 0)
        let brandNew = TaskItem(text: "新习惯", created: "2026-10-13")
        #expect(PlanStats.rows(history: [:], daily: [brandNew], today: today)[0].yesterdayEditable == false)
        let longer = Dictionary(uniqueKeysWithValues: (4...13).map {
            ("2026-10-" + Dates.twoDigits[$0], [id.uuidString])
        })
        let streak = PlanStats.rows(history: longer, daily: [rows[0].task], today: today)[0]
        #expect(streak.streak == 10 && streak.past.count == 6)
    }

    @Test func birthdaysParseLineAndMarks() {
        let people = Birthdays.parse("""
        金银花 7月18日
        小明 10-01
        小红 2026-03-08
        小刚 7月18
        这一行没有日期
        13月1日
        金银花 7月18日
        """)
        #expect(people == [Birthday(name: "金银花", month: 7, day: 18),
                           Birthday(name: "小明", month: 10, day: 1),
                           Birthday(name: "小红", month: 3, day: 8),
                           Birthday(name: "小刚", month: 7, day: 18)])
        #expect(Birthdays.parse("王 小明 7月18日") == [Birthday(name: "王 小明", month: 7, day: 18)])
        #expect(Birthdays.parse("7月18日") == [])
        #expect(Birthdays.line(Birthday(name: "金银花", month: 7, day: 18)) == "金银花 7月18日")
        #expect(Birthdays.marks([Birthday(name: "金银花", month: 7, day: 18),
                                 Birthday(name: "小刚", month: 7, day: 18)]) == [7 * 32 + 18: "金银花、小刚"])
        #expect(Birthdays.marks([Birthday(name: "越界", month: 13, day: 40)]) == [:])
    }

    @Test func mutationsRouteAndReturnChanged() {
        var data = CalendarData()
        let today = "2026-10-26"
        for target in [EditTarget.day(today), .daily, .backlog] {
            data.append(TaskItem(text: "x"), to: target, today: today)
            #expect(data.tasks(for: target).count == 1)
        }
        #expect(data.daily.first?.created == today, "习惯记创建日期")
        #expect(data.backlog.first?.created == nil, "其它列表不记")

        let habit = data.daily[0]
        let checked = data.toggle(habit.id, at: .daily, today: today)
        #expect(checked)
        #expect(data.dailyHistory[today] == [habit.id.uuidString])
        #expect(data.daily[0].done == false, "习惯的完成态只存 dailyHistory")
        let unchecked = data.toggle(habit.id, at: .daily, today: today)
        #expect(unchecked)
        #expect(data.dailyHistory[today] == nil, "取消勾选删空键")

        let backfilled = data.toggleHabit(habit.id, on: "2026-10-25", today: today)
        #expect(backfilled)
        #expect(data.dailyHistory["2026-10-25"] == [habit.id.uuidString])
        let todayAttempt = data.toggleHabit(habit.id, on: today, today: today)
        #expect(!todayAttempt, "今天走 toggle")
        let missingHabit = data.toggleHabit(UUID(), on: "2026-10-25", today: today)
        #expect(!missingHabit)

        let removed = data.removeTask(TaskReference(target: .daily, id: habit.id))
        #expect(removed)
        #expect(data.daily.isEmpty && data.dailyHistory.isEmpty, "删除习惯连同打点")
        let missing = data.toggle(UUID(), at: .backlog, today: today)
        #expect(!missing)
    }

    @Test func encodingDefaultsAndInvalidIdentities() throws {
        var data = CalendarData()
        data.append(TaskItem(text: "跑步"), to: .daily, today: "2026-10-01")
        data.append(TaskItem(text: "写论文"), to: .day("2026-10-13"), today: "2026-10-13")
        data.settings.referenceDate = "2026-10-01"
        data.settings.windowSize = WindowSize(width: 700, height: 640)
        let json = String(decoding: try data.encode(), as: UTF8.self)
        #expect(json.components(separatedBy: "\"created\"").count == 2, "只有每日习惯写创建日期")
        #expect(!json.contains("\"dailyHistory\""), "空集合不写键")
        #expect(!json.contains("\"done\" : false"), "未完成不写 done")
        #expect(try data.encode() == data.encode(), "编码确定")
        #expect(CalendarData.decode(try data.encode()) == data)

        let minimal = try #require(CalendarData.decode(Data(#"{"settings":{},"days":{}}"#.utf8)))
        #expect(minimal.daily.isEmpty && minimal.dailyHistory.isEmpty)
        #expect(minimal.settings.referenceDate == nil && minimal.settings.windowSize == nil)
        let withUnknown = Data(#"{"settings":{},"days":{},"gains":{},"categories":[],"dailyForDay":"2026-10-01"}"#.utf8)
        #expect(CalendarData.decode(withUnknown) != nil, "未知键忽略")

        let task = TaskItem(text: "重复")
        var duplicate = CalendarData(daily: [task, task])
        #expect(CalendarData.decode(try duplicate.encode()) == nil)
        duplicate.daily = [task]
        duplicate.dailyHistory = ["2026-10-14": ["名称不是身份"]]
        #expect(CalendarData.decode(try duplicate.encode()) == nil)
    }

    @Test func sessionAcceptsOnlyValidFields() {
        var data = CalendarData()
        let goal = TaskItem(text: "目标"), habit = TaskItem(text: "习惯"), event = TaskItem(text: "09:00-10:00 晨会")
        data.backlog = [goal]
        data.daily = [habit]
        data.setTasks([event], on: "2026-10-13")
        #expect(EditSession.accepts(.backlog, field: .list, in: data))
        #expect(!EditSession.accepts(.day("2026-10-13"), field: .list, in: data))
        #expect(EditSession.accepts(.day("2026-10-13"), field: .title(event.id), in: data))
        #expect(!EditSession.accepts(.backlog, field: .title(goal.id), in: data))
        #expect(!EditSession.accepts(.daily, field: .list, in: data))
        #expect(EditSession.accepts(.daily, field: .title(habit.id), in: data))
        let session = EditSession(target: .daily, data: data, caretLine: nil, field: .title(habit.id))
        #expect(session.text == "习惯" && session.caretLine == nil)
        let daySession = EditSession(target: .day("2026-10-13"), data: data, caretLine: nil, field: .title(event.id))
        #expect(daySession.text == "晨会" && daySession.preservedPrefix == "09:00-10:00")
        let multiline = daySession.tasks(from: " 晨会\r\n本周安排 \n")[0].text
        #expect(multiline == "09:00-10:00 晨会\n本周安排")
        #expect(TimePrefix.retimed(multiline, start: 600, end: 660) == "10:00-11:00 晨会\n本周安排")
        #expect(session.tasks(from: "晨跑\n拉伸")[0].text == "晨跑 拉伸")
    }

    @Test func editingSessionUndoAndRevertedDraft() {
        withStore { store in
            let target = EditTarget.backlog
            store.beginEditing(target)
            store.commit(target, text: "a")
            let ids = store.data.tasks(for: target).map(\.id)
            store.toggle(target, id: ids[0])

            store.beginEditing(target, line: 0)
            store.draft(target, text: "a1")
            store.draft(target, text: "a12")
            store.commit(target, text: "a12")
            #expect(store.data.tasks(for: target).map(\.text) == ["a12"])
            store.beginEditing(target)
            store.commit(target, text: "a12")
            store.undo()
            #expect(store.data.tasks(for: target).map(\.text) == ["a"])
            #expect(store.data.tasks(for: target)[0].done, "邻行完成态保留")
            store.undo()
            #expect(store.data.tasks(for: target)[0].done == false, "再撤销勾选")
            store.undo()
            #expect(store.data.tasks(for: target).isEmpty && !store.canUndo)
        }
        withStore { store in
            store.beginEditing(.backlog)
            store.commit(.backlog, text: "甲\n乙")
            store.beginEditing(.backlog, line: 0)
            store.draft(.backlog, text: "甲x\n乙")
            store.draft(.backlog, text: "甲\n乙")
            store.commit(.backlog, text: "甲\n乙")
            store.undo()
            #expect(store.data.backlog.isEmpty, "改回原样不留撤销点")
        }
        withStore { store in
            store.beginEditing(.backlog)
            store.draft(.backlog, text: "没有编辑器")
            store.finishEditing()
            #expect(!store.isEditing && store.data.backlog.map(\.text) == ["没有编辑器"])
        }
    }

    @Test func caretLandsAtTheEndOfTheClickedLine() {
        let text = "甲\n乙乙\n丙"
        #expect(TaskEditorView.caretPosition(for: 0, in: text) == 1)
        #expect(TaskEditorView.caretPosition(for: 1, in: text) == 4)
        #expect(TaskEditorView.caretPosition(for: nil, in: text) == 6)
        #expect(TaskEditorView.caretPosition(for: 9, in: text) == 6)
    }

    @Test func undoHistoryBoundsAndRedo() {
        func data(_ text: String) -> CalendarData {
            var data = CalendarData()
            data.setTasks([TaskItem(text: text)], on: "2026-10-13")
            return data
        }
        var history = UndoHistory()
        let a = data("a"), b = data("b")
        history.record(a)
        #expect(history.undo(current: b) == a && history.canRedo)
        #expect(history.redo(current: a) == b)
        history.record(data("c"))
        #expect(!history.canRedo, "新操作作废旧重做")

        for i in 0..<101 { history.record(data("\(i)")) }
        var current = data("current")
        var count = 0
        while let previous = history.undo(current: current) { current = previous; count += 1 }
        #expect(count == 100)
        history.clear()
        #expect(!history.canUndo && !history.canRedo)
    }
}
