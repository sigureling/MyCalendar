enum RailPlan {
    static let openEndMinutes = 30
    static let fallbackDuration = 60

    struct Resolved: Equatable, Sendable {
        let task: TaskItem
        let line: Int
        let span: TimePrefix.Span
        let start: Int
        let end: Int
    }

    struct Block: Equatable, Identifiable {
        let task: TaskItem
        let span: TimePrefix.Span
        let resolvedEnd: Int
        let column: Int
        let top: Int
        let bottom: Int
        let first: Bool
        var lane = 0
        var lanes = 1
        var yields = false
        var id: String { "\(task.id)-\(column)-\(first)" }
    }

    struct Band: Equatable {
        let column: Int
        let top: Int
        let bottom: Int
    }

    static func resolvedSpans(_ tasks: [TaskItem]) -> [Resolved] {
        var resolved: [Resolved] = []
        var occupied: [(Int, Int)] = []
        var untimed: [(Int, TaskItem)] = []
        for (line, task) in tasks.enumerated() {
            if let span = TimePrefix.parse(task.text) {
                let end = span.end ?? min(1440, span.start + openEndMinutes)
                resolved.append(Resolved(task: task, line: line, span: span, start: span.start, end: end))
                occupied.append((span.start, end))
            } else {
                untimed.append((line, task))
            }
        }
        var cursor = 540
        for (line, task) in untimed {
            while cursor + fallbackDuration <= 1440,
                  occupied.contains(where: { $0.0 < cursor + fallbackDuration && $0.1 > cursor }) {
                cursor += 30
            }
            let start = min(1440 - openEndMinutes, cursor)
            let end = min(1440, start + fallbackDuration)
            let span = TimePrefix.Span(start: start, end: end, body: task.title)
            resolved.append(Resolved(task: task, line: line, span: span, start: start, end: end))
            occupied.append((start, end))
            cursor = end
        }
        return resolved.sorted { ($0.start, $0.line) < ($1.start, $1.line) }
    }

    static func blocks(_ tasks: [TaskItem], avoiding bands: [Band] = []) -> [Block] {
        var blocks: [Block] = []
        for item in resolvedSpans(tasks) {
            var a = item.start
            for cut in [DayTimeRail.origin, DayTimeRail.origin + DayTimeRail.columnMinutes, 1440] where a < min(item.end, cut) {
                let b = min(item.end, cut)
                let slot = DayTimeRail.slot(a)
                blocks.append(Block(task: item.task, span: item.span, resolvedEnd: item.end,
                                    column: slot.column, top: slot.offset,
                                    bottom: slot.offset + b - a, first: a == item.start))
                a = b
            }
        }
        return assignLanes(blocks, avoiding: bands)
    }

    static func overlaps(_ block: Block, _ band: Band) -> Bool {
        block.column == band.column && block.top < band.bottom && block.bottom > band.top
    }

    private static func assignLanes(_ blocks: [Block], avoiding bands: [Band]) -> [Block] {
        var out: [Block] = []
        for column in 0..<2 {
            let sorted = blocks.filter { $0.column == column }
                .sorted { ($0.top, -$0.bottom) < ($1.top, -$1.bottom) }
            var group: [Block] = [], laneEnds: [Int] = [], groupEnd = Int.min
            func close() {
                let yields = group.contains { block in bands.contains { overlaps(block, $0) } }
                out += group.map { var b = $0; b.lanes = laneEnds.count; b.yields = yields; return b }
                group = []; laneEnds = []
            }
            for var block in sorted {
                if block.top >= groupEnd { close() }
                if let free = laneEnds.firstIndex(where: { $0 <= block.top }) {
                    block.lane = free; laneEnds[free] = block.bottom
                } else {
                    block.lane = laneEnds.count; laneEnds.append(block.bottom)
                }
                groupEnd = max(groupEnd, block.bottom)
                group.append(block)
            }
            close()
        }
        return out
    }
}
