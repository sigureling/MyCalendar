import Foundation
import Testing
@testable import MyCalCore

@Suite struct DatesAndTimeTests {

    @Test func keyRoundTripAndTimeOfDay() {
        for s in ["2024-02-29", "2026-01-01", "2026-12-31", "2033-12-22", "2000-02-29"] {
            #expect(Dates.key(testDate(s)) == s)
        }
        let day = testDate("2026-10-13")
        for hour in [0, 1, 12, 23] {
            let t = Dates.calendar.date(byAdding: .hour, value: hour, to: day)!
            #expect(Dates.key(t) == "2026-10-13")
        }
        let lastSecond = Dates.calendar.date(byAdding: .second, value: 86_399, to: Dates.startOfDay(day))!
        #expect(Dates.key(lastSecond) == "2026-10-13")

        #expect(Dates.monthTitle(testDate("2026-01-05")) == "2026年1月")
    }

    @Test func daysInMonthMatchesCalendar() {
        for year in [1900, 2024, 2026] {
            for month in 1...12 {
                let date = Dates.calendar.date(from: DateComponents(year: year, month: month, day: 1))!
                let expected = Dates.calendar.range(of: .day, in: .month, for: date)!.count
                #expect(Dates.daysInMonth(month: month, year: year) == expected)
            }
        }
    }

    @Test func gridMatchesIndependentReference() {
        for year in [2024, 2026] {
            for month in 1...12 {
                let monthDate = Dates.calendar.date(from: DateComponents(year: year, month: month, day: 1))!
                let dates = referenceGridDates(for: monthDate)
                let parts = Dates.gridParts(from: Dates.parts(monthDate))
                #expect(parts.count == dates.count && (parts.count == 35 || parts.count == 42))
                #expect(parts.first?.weekdayIndex == 0)
                for (date, part) in zip(dates, parts) { #expect(part == Dates.parts(date)) }
                #expect(Set(parts.map(\.key)).count == parts.count, "\(year)-\(month) 网格重复")
                #expect(parts.filter { $0.month == month && $0.year == year }.count
                        == Dates.calendar.range(of: .day, in: .month, for: monthDate)!.count)
            }
        }
    }

    @Test func weekdayMondayZeroAndHeadings() {
        for offset in 0...6 {
            let d = Dates.calendar.date(byAdding: .day, value: offset, to: testDate("2026-10-12"))!
            #expect(Dates.weekdayIndex(d) == offset)
        }
        #expect(Dates.dayHeading("2026-10-13") == ("10月13日", "周二"))
        #expect(Dates.dayHeading("not-a-day") == ("not-a-day", ""))
        for day in ["2026-10-12", "2026-10-16", "2026-10-18"] {
            #expect(Dates.key(Dates.monday(of: testDate(day))) == "2026-10-12")
        }
        #expect(Dates.key(Dates.monday(of: testDate("2027-01-01"))) == "2026-12-28")
        #expect(Dates.weekDistance(from: testDate("2026-10-19"), to: testDate("2026-10-25")) == 0)
        #expect(Dates.weekDistance(from: testDate("2026-10-19"), to: testDate("2026-10-26")) == 1)
        #expect(Dates.weekDistance(from: testDate("2026-10-01"), to: testDate("2026-09-27")) == -1)
        #expect(Dates.weekDistance(from: testDate("2026-10-01"), to: testDate("2027-01-04")) == 14)
    }

    @Test func nextMidnightIsNextDayOneSecondLater() {
        for key in ["2026-03-29", "2026-10-25", "2026-12-31", "2028-02-28"] {
            let now = Dates.calendar.date(byAdding: .hour, value: 23, to: testDate(key))!
            let midnight = Dates.nextMidnight(after: now)
            #expect(midnight > now && Dates.key(midnight) != key)
            #expect(Dates.calendar.dateComponents([.hour, .minute, .second], from: midnight)
                    == DateComponents(hour: 0, minute: 0, second: 1))
        }
    }

    @Test func festivalsFollowTheirRules() {
        let table: [(Int, Int, String)] = [
            (1, 1, "元旦"), (5, 1, "劳动节"), (10, 1, "国庆节"), (12, 25, "圣诞节"),
        ]
        for (month, day, name) in table {
            let key = String(format: "2026-%02d-%02d", month, day)
            #expect(festival(testDate(key)) == name, "\(key)")
        }
        #expect(festival(testDate("2026-05-10")) == "母亲节")
        #expect(festival(testDate("2026-06-21")) == "父亲节")
        #expect(festival(testDate("2026-11-26")) == "感恩节")
        #expect(festival(testDate("2028-05-14")) == "母亲节")
        #expect(festival(testDate("2028-02-29")) == nil)
        #expect(festival(testDate("2026-05-09")) == nil)
    }

    @Test func leadingTimeParsing() {
        for text in ["下午2:30-下午3:30 讨论", "2:30pm - 3:30pm 讨论", "14：30至15：30 讨论",
                     "下午2:30-3:30 讨论", "14.30-15.30 讨论"] {
            #expect(TimePrefix.parse(text) == TimePrefix.Span(start: 870, end: 930, body: "讨论"))
        }
        #expect(TimePrefix.parse("9点开会") == TimePrefix.Span(start: 540, end: nil, body: "开会"))
        #expect(TimePrefix.parse("9点半 站会") == TimePrefix.Span(start: 570, end: nil, body: "站会"))
        #expect(TimePrefix.parse("下午2点-4点半 实验") == TimePrefix.Span(start: 840, end: 990, body: "实验"))
        #expect(TimePrefix.parse("中午12点 午饭") == TimePrefix.Span(start: 720, end: nil, body: "午饭"))
        #expect(TimePrefix.parse("9-11 写论文") == TimePrefix.Span(start: 540, end: 660, body: "写论文"))
        #expect(TimePrefix.parse("2-4pm 组会") == TimePrefix.Span(start: 840, end: 960, body: "组会"))
        #expect(TimePrefix.parse("9.30 跑步") == TimePrefix.Span(start: 570, end: nil, body: "跑步"))
        #expect(TimePrefix.parse("0.25，0.75（2b）") == nil)
        #expect(TimePrefix.parse("1. 买菜") == nil)
        #expect(TimePrefix.parse("3-5个苹果") == nil)
        #expect(TimePrefix.parse("2026 年度计划") == nil)
        #expect(TimePrefix.parse("写论文 9:00") == nil)
        #expect(TimePrefix.parse("9:00 - 计划尚未确定")?.body == "- 计划尚未确定")
        #expect(TimePrefix.parse("23:30-24:00 阅读")?.end == 1440)
        #expect(TimePrefix.parse("24:00 开始") == nil)
        #expect(TimePrefix.clockText(0) == "00:00" && TimePrefix.clockText(1440) == "24:00")
        #expect(TimePrefix.rangeText(840, 930) == "14:00-15:30")

        #expect(FocusTimer.format(seconds: 1505) == "25:05")

        let b = TimeBox.parse(TaskItem(text: "2:30pm - 3:30pm 讨论"), on: Dates.parts(testDate("2026-10-13")))
        #expect(Dates.calendar.component(.hour, from: b!.start) == 14)
        #expect(Dates.calendar.component(.hour, from: b!.end!) == 15)
        #expect(TimeBox.parse(TaskItem(text: "23:30-24:00 阅读"), on: Dates.parts(testDate("2026-10-31")))?.end
                == testDate("2026-11-01"))
    }

    private func box(_ text: String, at hour: Int, _ minute: Int = 0,
                     end: (Int, Int)? = nil, done: Bool = false) -> TimeBox {
        let day = testDate("2026-10-13")
        let start = Dates.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        let endDate = end.flatMap { Dates.calendar.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: day) }
        return TimeBox(id: UUID(), text: text, start: start, end: endDate, isDone: done)
    }

    @Test func timeBoxScheduling() {
        let morning = Dates.calendar.date(bySettingHour: 9, minute: 5, second: 0, of: testDate("2026-10-13"))!
        let noEnd = box("10:00 无结束", at: 10)
        let withEnd = box("9:30-11:00 长会", at: 9, 30, end: (11, 0))
        let finished = box("9:00-10:00 已结束", at: 9, end: (10, 0))
        #expect(TimeBox.next(after: morning, in: [noEnd, withEnd])?.text == "9:30-11:00 长会")
        #expect(TimeBox.next(after: morning, in: []) == nil)

        let dueNow = Dates.calendar.date(bySettingHour: 10, minute: 5, second: 0, of: testDate("2026-10-13"))!
        #expect(TimeBox.due(at: dueNow, in: [noEnd])?.text == "10:00 无结束")
        #expect(TimeBox.due(at: dueNow, in: [withEnd])?.text == "9:30-11:00 长会")
        #expect(TimeBox.due(at: dueNow, in: [finished]) == nil)
        #expect(TimeBox.due(at: dueNow, in: [noEnd, withEnd])?.text == "10:00 无结束")
        let late = Dates.calendar.date(bySettingHour: 9, minute: 10, second: 1, of: testDate("2026-10-13"))!
        #expect(TimeBox.due(at: late, in: [box("9:00 早", at: 9)]) == nil, "超过 grace 不再补发")
    }

    @MainActor
    @Test func focusSessionLifecycle() {
        let session = FocusSession()
        #expect(session.durationMinutes == FocusTimer.defaultMinutes && !session.canReset)
        session.adjust(by: 5)
        #expect(session.durationMinutes == 30 && session.canReset)
        session.reset()
        #expect(session.durationMinutes == FocusTimer.defaultMinutes && !session.canReset)

        let task = FocusTimer.ActiveTask(id: UUID(), dayKey: "2026-10-13", title: "读论文", start: 600, end: 645)
        let at = { (hour: Int, minute: Int) in
            Dates.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: testDate("2026-10-13"))!
        }
        session.prepare(task, now: at(10, 15))
        #expect(session.durationMinutes == 30 && session.canReset)
        session.prepare(task, now: at(11, 30))
        #expect(session.durationMinutes == 1, "已过结束时间按 1 分钟")
        session.prepare(task, now: at(9, 0))
        #expect(session.durationMinutes == 45, "未来任务不超过总时长")
        session.prepare(task, now: at(10, 15))
        #expect(session.durationMinutes == 30)
        let t0 = testDate("2026-10-13")
        session.start(now: t0)
        #expect(session.isRunning && session.remainingSeconds(at: t0.addingTimeInterval(60)) == 29 * 60)
        session.pause(now: t0.addingTimeInterval(60))
        #expect(!session.isRunning && session.phase != .idle)
        #expect(session.remainingSeconds(at: t0.addingTimeInterval(120)) == 29 * 60)
        session.reset()
        #expect(session.phase == .idle && session.durationMinutes == 30 && session.boundTask == task)
        session.reset()
        #expect(session.boundTask == nil && session.durationMinutes == FocusTimer.defaultMinutes && !session.canReset)
    }

    private func festival(_ date: Date) -> String? {
        let p = Dates.parts(date)
        return Festivals.gregorian(month: p.month, day: p.day, weekdayIndex: p.weekdayIndex)
    }
}
