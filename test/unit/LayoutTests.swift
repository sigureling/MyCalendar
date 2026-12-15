import CoreGraphics
import Foundation
import Testing
@testable import MyCalCore

@Suite @MainActor struct LayoutTests {

    private func monthDays(_ month: String = "2026-10-01", today: String = "2026-10-13",
                           marks: [String: HolidayMark] = [:], birthdays: [Birthday] = []) -> [DayModel] {
        var data = CalendarData()
        data.birthdays = birthdays
        return MonthModel.grid(displayMonth: testDate(month), todayKey: today,
                               data: data, holidays: marks).days
    }

    private func day(_ models: [DayModel], _ key: String) -> DayModel? {
        models.first { $0.key == key }
    }

    @Test func monthGridDaysAndWeekOffsets() {
        let days = monthDays()
        #expect(days.count == 35)
        #expect(days.first?.key == "2026-09-28" && days.last?.key == "2026-11-01")
        #expect(days.filter(\.inMonth).count == 31)
        #expect(days.filter(\.isToday).map(\.key) == ["2026-10-13"])
        #expect(day(days, "2026-10-01")?.subtext == "国庆节")
        #expect(day(days, "2026-10-13")?.subtext == nil)

        let marks: [String: HolidayMark] = [
            "2026-10-08": HolidayMark(title: "假期", isWorkday: false),
            "2026-10-17": HolidayMark(title: "补班", isWorkday: true),
        ]
        let holidayDays = monthDays(marks: marks)
        #expect(day(holidayDays, "2026-10-08")?.isRest == true)
        #expect(day(holidayDays, "2026-10-17")?.isRest == false)
        #expect(day(holidayDays, "2026-10-18")?.isRest == true)
        #expect(day(holidayDays, "2026-10-17")?.subtext == "补班")

        let birthdays = [Birthday(name: "小明", month: 10, day: 1),
                         Birthday(name: "金银花", month: 10, day: 13)]
        let plain = monthDays(birthdays: birthdays)
        #expect(day(plain, "2026-10-01")?.subtext == "小明", "生日盖过公历节日")
        #expect(day(plain, "2026-10-13")?.subtext == "金银花")
        let marked = monthDays(marks: ["2026-10-01": HolidayMark(title: "假期", isWorkday: false)],
                               birthdays: birthdays)
        #expect(day(marked, "2026-10-01")?.subtext == "假期", "系统节假日优先于生日")

        var data = CalendarData()
        data.setTasks([TaskItem(text: "甲"), TaskItem(text: "乙")], on: "2026-10-13")
        data.settings.referenceDate = "2026-10-01"
        let grid = MonthModel.grid(displayMonth: testDate("2026-10-01"), todayKey: "2026-10-13",
                                   data: data, holidays: [:])
        #expect(day(grid.days, "2026-10-13")?.agenda.map(\.task.text) == ["甲", "乙"])
        #expect(grid.weekOffsets == [0, 1, 2, 3, 4])
        data.settings.referenceDate = "2026-10-15"
        #expect(MonthModel.grid(displayMonth: testDate("2026-10-01"), todayKey: "2026-10-13",
                                data: data, holidays: [:]).weekOffsets == [-2, -1, 0, 1, 2])
        data.settings.referenceDate = nil
        #expect(MonthModel.grid(displayMonth: testDate("2026-10-01"), todayKey: "2026-10-13",
                                data: data, holidays: [:]).weekOffsets.isEmpty)
    }

    @Test func gridGeometry() {
        let plain = GridLayout(size: CGSize(width: 700, height: 600), rows: 6)
        let gutter = GridLayout(size: CGSize(width: 700, height: 600), rows: 6, gutter: true)
        #expect(abs(plain.cellWidth - (700 - GridLayout.spacing * 6) / 7) < 0.001)
        #expect(abs(plain.cellHeight - (600 - GridLayout.spacing * 5) / 6) < 0.001)
        #expect(gutter.cellWidth < plain.cellWidth)
        #expect(abs(gutter.cellWidth - (700 - GridLayout.weekInset - GridLayout.spacing * 6) / 7) < 0.001)
        #expect(GridLayout(size: .zero, rows: 6).cellWidth == 10)
        let plan = PlanLayout(width: 700, spacing: 7)
        #expect(abs(plan.habit + 3.5 - (plain.cellWidth * 5 + GridLayout.spacing * 4.5)) < 0.001)
        #expect(abs(plan.habit + plan.backlog + 7 - 700) < 0.001)
        let day = PlanLayout(width: 700 - GridLayout.weekInset, spacing: 7)
        #expect(abs(GridLayout.weekInset + day.habit + 3.5 - (GridLayout.weekInset + gutter.cellWidth * 5 + GridLayout.spacing * 4.5)) < 0.001)

        let visible = CGRect(x: 0, y: 0, width: 1512, height: 900)
        let f = WindowLayout.frame(size: CGSize(width: 760, height: 800), in: visible)
        #expect(f.maxX == visible.maxX - WindowLayout.marginRight)
        #expect(f.maxY == visible.maxY - WindowLayout.marginTop)
        #expect(WindowLayout.frame(size: CGSize(width: 100, height: 100), in: visible).size == WindowLayout.minSize)
    }

    @Test func swipeThresholdDirectionAndMomentum() {
        var s = SwipeSwitch()
        _ = s.handle(dx: 0, dy: 0, phase: .began, momentumPhase: [])
        #expect(s.handle(dx: -20, dy: -2, phase: .changed, momentumPhase: []) == .none)
        #expect(s.handle(dx: -30, dy: -4, phase: .changed, momentumPhase: []) == .nextMonth)
        #expect(s.handle(dx: -60, dy: 0, phase: .changed, momentumPhase: []) == .none)
        #expect(s.handle(dx: -80, dy: 0, phase: [], momentumPhase: .changed) == .none, "动量不连切")
        _ = s.handle(dx: 0, dy: 0, phase: .ended, momentumPhase: [])

        #expect(s.drag(dx: 50, dy: 2) == .prevMonth)
        #expect(s.drag(dx: -40, dy: 0) == .none)
        #expect(s.drag(dx: -80, dy: -120) == .none, "纵向为主不切")
        #expect(s.drag(dx: -46, dy: 0) == .nextMonth)

        var nav = Navigation(month: testDate("2026-10-15"))
        nav.goToMonth(testDate("2026-12-01"))
        #expect(nav.direction == 1 && nav.month == testDate("2026-12-01"))
        nav.goToMonth(testDate("2025-03-01"))
        #expect(nav.direction == -1 && nav.month == testDate("2025-03-01"))
        nav.openDay("2026-12-31")
        #expect(nav.day == "2026-12-31" && Dates.month(nav.month) == 12)
        nav.showMonth(direction: -1)
        #expect(nav.day == nil && nav.direction == -1)
    }

    @Test func railSlotsAndDragSnapping() {
        #expect(DayTimeRail.slot(60) == (0, 0))
        #expect(DayTimeRail.slot(780) == (1, 0))
        #expect(DayTimeRail.slot(0) == (1, 660))
        #expect(DayTimeRail.hour(column: 1, index: 11) == 0)
        #expect(DayTimeRail.period(0) == .night)
        #expect(DayTimeRail.period(359) == .night)
        #expect(DayTimeRail.period(360) == .morning)
        #expect(DayTimeRail.period(719) == .morning)
        #expect(DayTimeRail.period(720) == .afternoon)
        #expect(DayTimeRail.period(1079) == .afternoon)
        #expect(DayTimeRail.period(1080) == .evening)
        #expect(DayTimeRail.period(1439) == .evening)
        #expect(DayTimeRail.y(offset: 720, height: 740) == 730)
        #expect(DayTimeRail.offset(y: 10 + 187, height: 740) == 180)
        #expect(DayTimeRail.span(column: 0, from: 490, to: 580, height: 740) == (540, 630))
        #expect(DayTimeRail.span(column: 0, from: 580, to: 490, height: 740) == (540, 630))
        #expect(DayTimeRail.span(column: 1, from: 610, to: 730, height: 740) == (1380, 1440))
        #expect(DayTimeRail.span(column: 1, from: 730, to: 610, height: 740) == (0, 60))
        #expect(DayTimeRail.hidesHourLabel(column: 0, index: 3, now: 245, height: 740))
        #expect(!DayTimeRail.hidesHourLabel(column: 1, index: 3, now: 245, height: 740))
        #expect(DayTimeRail.sunMinute(418) == 390)
        #expect(DayTimeRail.sunBand(418) == RailPlan.Band(column: 0, top: 300, bottom: 360))

        let tasks = ["12:00-14:00 实验", "12:30-13:00 电话", "9:00 站会", "10:00-11:00 读论文", "没写时间"]
            .map { TaskItem(text: $0) }
        let blocks = RailPlan.blocks(tasks)
        let line = { (block: RailPlan.Block) in tasks.firstIndex(of: block.task)! }
        let shape = blocks.map { [line($0), $0.column, $0.top, $0.bottom, $0.lane, $0.lanes, $0.first ? 1 : 0] }
        #expect(Set(shape) == [[0, 0, 660, 720, 0, 2, 1], [1, 0, 690, 720, 1, 2, 1], [0, 1, 0, 60, 0, 1, 0],
                               [2, 0, 480, 510, 0, 1, 1], [3, 0, 540, 600, 0, 1, 1], [4, 0, 600, 660, 0, 1, 1]], "无时间自动兜底空档")
        let crossing = RailPlan.blocks([TaskItem(text: "11:00-14:00 实验")])
        #expect(crossing.map(\.startMinute) == [660, 780])
        #expect(crossing.map { DayTimeRail.period($0.startMinute) } == [.morning, .afternoon])
        #expect(DayTimeRail.movedSpan(start: 540, end: 600, column: 0, y: 10 + 300, grabOffset: 0, height: 740) == (360, 420))
        #expect(DayTimeRail.movedSpan(start: 540, end: 600, column: 1, y: 10 + 60, grabOffset: 0, height: 740) == (840, 900))
        #expect(DayTimeRail.resizedSpan(start: 540, end: 600, edge: .bottom, column: 0, y: 10 + 600, height: 740) == (540, 660))
        #expect(DayTimeRail.resizedSpan(start: 540, end: 600, edge: .top, column: 0, y: 10 + 525, height: 740) == (585, 600))
        let band = DayTimeRail.sunBand(418)
        let yielding = RailPlan.blocks(["6:30-7:30 早饭", "7:00-8:00 通勤", "9:00-10:00 站会"].map { TaskItem(text: $0) },
                                       avoiding: [band])
        #expect(yielding.map(\.yields) == [true, true, false])

        var monthData = CalendarData()
        monthData.setTasks([TaskItem(text: "09:00-12:00 写论文", done: true), TaskItem(text: "15:00-16:30 开会")], on: "2026-10-13")
        #expect(monthData.setNote(" 晴，心情不错\n", on: "2026-10-13") && !monthData.setNote("晴，心情不错", on: "2026-10-13"))
        let monthGrid = MonthModel.grid(displayMonth: testDate("2026-10-01"), todayKey: "2026-10-13", data: monthData, holidays: [:])
        let oct13 = day(monthGrid.days, "2026-10-13")
        #expect(oct13?.note == "晴，心情不错")
        #expect(oct13?.agenda.map(\.text) == ["09:00 写论文", "15:00 开会"] && oct13?.agenda.first?.task.done == true)
        #expect(monthData.setNote("早\n晚", on: "2026-10-14") && monthData.notes["2026-10-14"] == "早\n晚")
    }

    @Test func overviewFollowsTimeline() {
        let tasks = ["伦敦逛", "14:00-15:00 开会", "看演出", "9:12 火车", "10:00"].map { TaskItem(text: $0) }
        let lines = DaySchedule.lines(tasks, timed: true)
        #expect(lines.map(\.text) == ["09:12 火车", "10:00", "14:00 开会", "伦敦逛", "看演出"])
        #expect(lines.map(\.index) == [3, 4, 1, 0, 2])

        let goals = [TaskItem(text: "已完成", done: true), TaskItem(text: "进行中A"), TaskItem(text: "进行中B")]
        let untimed = DaySchedule.lines(goals, timed: false)
        #expect(untimed.map(\.text) == ["进行中A", "进行中B", "已完成"])
        #expect(untimed.map(\.index) == [1, 2, 0])
        #expect(DayTimeRail.quickSpan(column: 0, y: 555, height: 740) == (600, 660))
    }

    @Test func dayPlanningAndEditing() {
        withStore { store in
            let dayKey = "2026-10-26"
            let target = EditTarget.day(dayKey)
            let emptyID = store.planTime(start: 600, end: 660, day: dayKey)
            #expect(store.isEditing(target, field: .title(emptyID)))
            store.finishEditing()
            #expect(store.data.tasks(on: dayKey).isEmpty && !store.canUndo)

            let id = store.planTime(start: 840, end: 900, day: dayKey)
            #expect(store.isEditing(target, field: .title(id)))
            #expect(RailPlan.blocks(store.data.tasks(on: dayKey)).count == 1)
            store.draft(target, text: "写论文", field: .title(id))
            store.rescheduleTask(day: dayKey, id: id, start: 840, end: 930)
            #expect(store.isEditing(target, field: .title(id)))
            #expect(store.data.tasks(on: dayKey).map(\.text) == ["14:00-15:30 写论文"])
            store.commit(target, text: "写论文", field: .title(id))
            #expect(store.data.tasks(on: dayKey).map(\.text) == ["14:00-15:30 写论文"])
            store.rescheduleTask(day: dayKey, id: id, start: 960, end: 1050)
            #expect(store.data.tasks(on: dayKey).map(\.text) == ["16:00-17:30 写论文"])
            store.undo()
            #expect(store.data.tasks(on: dayKey).map(\.text) == ["14:00-15:30 写论文"])
            store.undo()
            #expect(store.data.tasks(on: dayKey).isEmpty)
        }
        withStore { store in
            let dayKey = "2026-10-26"
            let target = EditTarget.day(dayKey)
            let late = store.addTask(target, text: "14:00-15:00 组会", edit: false)
            _ = store.addTask(target, text: "09:00-10:00 站会", edit: false)
            #expect(store.data.tasks(on: dayKey).map(\.text) == ["09:00-10:00 站会", "14:00-15:00 组会"])
            store.toggle(target, id: late)
            store.beginEditing(target, field: .title(late))
            store.commit(target, text: "8:00-8:30 早饭", field: .title(late))
            let tasks = store.data.tasks(on: dayKey)
            #expect(tasks.map(\.text) == ["8:00-8:30 早饭", "09:00-10:00 站会"])
            #expect(tasks[0].id == late && tasks[0].done)
        }
    }
}
