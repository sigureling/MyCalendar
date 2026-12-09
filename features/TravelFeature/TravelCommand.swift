import AppKit
import FeatureKit

@MainActor
public enum TravelCommand {
    public static func run(_ args: [String], root: URL) -> Int32 {
        let dataFile = TravelStore.fileURL(root: root)
        if let path = Offscreen.value("--export-pdf", in: args) {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.prohibited)
            guard let data = seedData(root: root, real: args.contains("--real-data")) else { return 1 }
            return exportPDF(path: path, data: data)
        }
        if args.contains("--verify-data") {
            return verifyData(dataFile)
        }
        return AgentCLI.run(args, fileURL: dataFile)
    }

    private static func exportPDF(path: String, data: AppData) -> Int32 {
        let store = TravelStore(previewData: data)
        guard let trip = store.trips.first else {
            print("✗ 没有可导出的旅行")
            return 1
        }
        var pdf: Data?, finished = false
        Task { pdf = await PDFExportController.render(tripID: trip.id, store: store); finished = true }
        let deadline = Date().addingTimeInterval(30)
        while !finished, Date() < deadline { Offscreen.pump(0.05) }
        guard let pdf, (try? pdf.write(to: URL(fileURLWithPath: path))) != nil else {
            print("✗ 写入失败：\(path)")
            return 1
        }
        print("✓ PDF 已写入 \(path)")
        return 0
    }

    private static func seedData(root: URL, real: Bool) -> AppData? {
        let url = real ? TravelStore.fileURL(root: root) : root.appendingPathComponent("test/fixtures/travel.json")
        guard let data = try? TravelStore.readData(at: url) else {
            print(real ? "✗ 无法读取真实数据：\(url.path)" : "✗ 缺少演示数据：\(url.path)")
            return nil
        }
        return data
    }

    private static func verifyData(_ url: URL) -> Int32 {
        print("文件: \(url.path)")
        guard FileManager.default.fileExists(atPath: url.path) else {
            print("✗ 数据文件不存在（未创建文件）")
            return 1
        }
        do {
            let data = try TravelStore.readData(at: url)
            let used = Set(data.trips.flatMap { $0.stops.map(\.placeID) })
            let stopCount = data.trips.reduce(0) { $0 + $1.stops.count }
            print("地点: \(data.places.count)（未加入旅行 \(data.places.filter { !used.contains($0.id) }.count)），旅行: \(data.trips.count)，站点: \(stopCount)")
            let issues = data.validationIssues
            if !issues.isEmpty {
                issues.forEach { print("✗ \($0)") }
                return 1
            }
            print("✓ 数据文件读取正常")
            return 0
        } catch {
            print("✗ 数据文件存在但解析失败（未做任何覆盖）：\(error.localizedDescription)")
            return 1
        }
    }
}
