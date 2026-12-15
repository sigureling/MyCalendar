import AppKit
import FeatureKit
import TravelFeature

@MainActor
public func runApp() {
    if let module = ModuleApp.current {
        CalendarIntegrations.runModuleApp(module, root: DataFile.locateRoot())
        return
    }
    let args = CommandLine.arguments
    if args.count > 1, args[1] == "travel" {
        exit(TravelCommand.run(Array(args.dropFirst(2)), root: DataFile.locateRoot()))
    }
    if args.contains("--verify-data") {
        exit(verifyData())
    }

    let app = NSApplication.shared
    let delegate = AppDelegate()
    retainedDelegate = delegate
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.run()
}

@MainActor
private func verifyData() -> Int32 {
    let file = DataFile(root: DataFile.locateRoot())
    let result = file.load(readOnly: true)
    print("文件: \(file.fileURL.path)")
    print("天数: \(result.data.days.count)，任务: \(result.data.taskCount)，生日: \(result.data.birthdays.count) 位")
    switch result.outcome {
    case .recovered(let snapshot, let wasCorrupt):
        let why = wasCorrupt ? "损坏" : "缺失"
        print("⚠ 数据文件\(why)，可从每日快照 \(snapshot) 恢复（启动 App 时自动写回；自检不写）")
        return 1
    case .corrupt:
        print("✗ 数据文件存在但解析失败（未做任何覆盖）")
        return 1
    case .unreadable:
        print("✗ 数据文件存在但无法读取（未做任何覆盖）")
        return 1
    case .firstRun:
        print("✗ 数据文件不存在（未创建文件）")
        return 1
    case .loaded:
        break
    }
    let keys = result.data.days.keys.sorted()
    if let first = keys.first, let last = keys.last {
        print("日期范围: \(first) ~ \(last)")
    }
    print("✓ 数据文件读取正常")
    return 0
}

@MainActor private var retainedDelegate: AppDelegate?
