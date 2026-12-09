import Foundation

enum Birthdays {

    static func parse(_ text: String) -> [Birthday] {
        let linePattern = /(?:\d{4}[-\/.])?(\d{1,2})(?:[-\/.]|月)(\d{1,2})日?$/
        var seen = Set<Birthday>()
        return text.split(whereSeparator: \.isNewline).compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.contains(where: \.isNumber), let match = line.firstMatch(of: linePattern),
                  let month = Int(match.1), let day = Int(match.2),
                  (1...12).contains(month), (1...Dates.daysInMonth(month: month, year: 2000)).contains(day) else { return nil }
            let name = String(line[line.startIndex..<match.range.lowerBound]).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            let person = Birthday(name: name, month: month, day: day)
            return seen.insert(person).inserted ? person : nil
        }
    }

    static func line(_ person: Birthday) -> String { "\(person.name) \(person.month)月\(person.day)日" }

    static func marks(_ people: [Birthday]) -> [Int: String] {
        var marks: [Int: String] = [:]
        for p in people where (1...12).contains(p.month) && (1...31).contains(p.day) {
            let key = p.month * 32 + p.day
            marks[key] = marks[key].map { "\($0)、\(p.name)" } ?? p.name
        }
        return marks
    }
}
