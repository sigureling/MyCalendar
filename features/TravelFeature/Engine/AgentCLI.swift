import Foundation

enum AgentCLI {
    static func run(_ args: [String], fileURL: URL, readInput: (String) throws -> Data = AgentCLI.readInput,
                           print: (String) -> Void = { Swift.print($0) }) -> Int32 {
        let dryRun = args.contains("--dry-run")
        let args = args.filter { $0 != "--dry-run" }
        do {
            var data = try load(fileURL)
            switch (args.first, args.count) {
            case ("list", 1):
                print(list(data))
                return 0
            case ("show", 2):
                print(try json(AgentAPI.export(tripID: tripID(args[1], in: data), from: data)))
                return 0
            case ("plan", 2):
                let result = try AgentAPI.plan(try decodePlan(readInput(args[1])), into: &data)
                return try finish(data, report: result.report + ["旅行 ID：\(result.tripID)"],
                                  to: fileURL, dryRun: dryRun, print: print)
            case ("modify", 3):
                let id = try tripID(args[1], in: data)
                let report = try AgentAPI.modify(tripID: id, with: decodePlan(readInput(args[2])), data: &data)
                return try finish(data, report: report, to: fileURL, dryRun: dryRun, print: print)
            default:
                print(usage)
                return args.first == "help" ? 0 : 2
            }
        } catch {
            print("✗ \(error.localizedDescription)")
            return 1
        }
    }

    static let usage = """
    用法：
      ./scripts/travel.sh list                              列出旅行和地点
      ./scripts/travel.sh show <旅行ID或名称>               输出旅行计划 JSON
      ./scripts/travel.sh plan <计划.json|-> [--dry-run]     新建旅行
      ./scripts/travel.sh modify <旅行ID或名称> <计划.json|-> [--dry-run]   改写这次旅行
    计划格式与约束见 docs/travel-ai.md。
    """

    static func readInput(_ path: String) throws -> Data {
        path == "-" ? FileHandle.standardInput.readDataToEndOfFile() : try Data(contentsOf: URL(fileURLWithPath: path))
    }

    private static func load(_ url: URL) throws -> AppData {
        FileManager.default.fileExists(atPath: url.path) ? try TravelStore.readData(at: url) : AppData()
    }

    private static func finish(_ data: AppData, report: [String], to url: URL, dryRun: Bool,
                               print: (String) -> Void) throws -> Int32 {
        let issues = data.validationIssues
        guard issues.isEmpty else { throw AgentError("数据校验失败：\(issues.joined(separator: "；"))") }
        if !dryRun { try TravelStore.writeData(data, to: url) }
        report.forEach { print("• \($0)") }
        print(dryRun ? "（--dry-run：未写入）" : "✓ 已写入 \(url.path)")
        return 0
    }

    private static func decodePlan(_ data: Data) throws -> TripPlan {
        try AgentAPI.checkKeys(data)
        do {
            return try JSONDecoder().decode(TripPlan.self, from: data)
        } catch let DecodingError.keyNotFound(key, context) {
            throw AgentError("计划 JSON 缺少字段 \(path(context.codingPath + [key]))")
        } catch let DecodingError.typeMismatch(_, context), let DecodingError.valueNotFound(_, context) {
            throw AgentError("计划 JSON 字段类型不对：\(path(context.codingPath))")
        } catch {
            throw AgentError("计划 JSON 无法解析：\(error.localizedDescription)")
        }
    }

    private static func path(_ keys: [CodingKey]) -> String {
        keys.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" }
            .joined().trimmingCharacters(in: ["."])
    }

    private static func tripID(_ text: String, in data: AppData) throws -> UUID {
        if let id = UUID(uuidString: text), data.trips.contains(where: { $0.id == id }) { return id }
        let matches = data.trips.filter { $0.name == text }
        guard matches.count == 1 else {
            throw AgentError(matches.isEmpty ? "找不到旅行“\(text)”" : "有 \(matches.count) 次旅行都叫“\(text)”，请改用 ID")
        }
        return matches[0].id
    }

    private static func list(_ data: AppData) -> String {
        var lines = ["旅行（\(data.trips.count)）："]
        for trip in data.trips {
            let dates = [trip.startDate, trip.endDate]
                .map { $0.map(TravelDay.format) ?? "?" }.joined(separator: " ~ ")
            lines.append("  \(trip.id)  \(trip.name)  \(trip.stops.count) 站  \(dates)")
        }

        let tripsByPlace = TravelStore.tripsByPlace(in: data.trips)

        lines.append("地点（\(data.places.count)）：")
        for place in data.places {
            let names = (tripsByPlace[place.id] ?? []).map(\.name)
            let coord = String(format: "%.4f, %.4f", place.latitude, place.longitude)
            let usage = names.isEmpty ? "未加入旅行" : names.joined(separator: "、")
            lines.append("  \(place.id)  \(place.name)  (\(coord))  \(place.countryTitle ?? "国家未识别")  \(usage)")
        }
        return lines.joined(separator: "\n")
    }

    private static func json(_ plan: TripPlan) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(plan), as: UTF8.self)
    }
}
