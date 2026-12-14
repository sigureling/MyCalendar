import Testing
import Foundation

@Suite struct ArchitectureTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func swiftFiles(_ base: String) -> [(path: String, text: String)] {
        let top = root.appendingPathComponent(base)
        let paths = (FileManager.default.enumerator(atPath: top.path)?.allObjects as? [String]) ?? []
        return paths.filter { $0.hasSuffix(".swift") }.sorted().compactMap { path in
            guard let text = try? String(contentsOf: top.appendingPathComponent(path), encoding: .utf8) else { return nil }
            return (path: path, text: text)
        }
    }

    private static let srcFiles = swiftFiles("src")
    private static let guideFiles = srcFiles.map { (path: "src/" + $0.path, text: $0.text) }
        + swiftFiles("features").filter { $0.path.contains("/Views/") }.map { (path: "features/" + $0.path, text: $0.text) }
    private static let sources: [(path: String, name: String, layer: String, text: String)] = srcFiles.map { file in
        let parts = file.path.split(separator: "/").map(String.init)
        return (path: file.path, name: parts.last!, layer: parts[0], text: file.text)
    }

    @Test func sourceStyleRules() {
        let literals = ["Color(red:", "Color(white:", "Color(hue:", "Color(.sRGB", "Color.white", "Color.black",
                        "NSColor(red:", "NSColor(white:", "NSColor(srgbRed:", "NSColor(calibrated", "#colorLiteral"]
        let guides = ["双击", "单击", "点击", "拖到", "拖进", "点右", "点上方", "Esc 完成", "即可"]
        var guideIssues: [String] = []
        for (path, text) in Self.guideFiles {
            for literal in text.matches(of: /"[^"\n]*"/) {
                for word in guides where literal.output.contains(word) {
                    guideIssues.append("\(path) 含引导字 \(literal.output)")
                }
            }
        }
        #expect(guideIssues.isEmpty, "\(guideIssues.joined(separator: "\n"))")

        let timerIssues = [("hasVerticalScroller = true", "出现垂直滚动条"), ("repeats: true", "出现重复定时器"),
                           ("scheduledTimer", "出现 scheduledTimer"), ("Timer(fire:", "直接构造 Timer，改用 OneShotTimer"),
                           ("Timer(timeInterval:", "直接构造 Timer，改用 OneShotTimer")]
        for (path, name, _, text) in Self.sources {
            var issues: [String] = []
            if !path.hasPrefix("App/Themes/"), path != "App/Theme.swift" {
                for literal in literals where text.contains(literal) {
                    issues.append("\(path) 含颜色字面量 \(literal)，颜色只能写在 App/Themes/ 或 Theme.swift")
                }
            }
            let scrolls = text.replacingOccurrences(of: "NSScrollView(", with: "")
                .components(separatedBy: "ScrollView(").count - 1
            if scrolls > 0 {
                if !["PlanBarView.swift"].contains(name) { issues.append("\(name) 使用了滚动视图") }
                let hidden = text.components(separatedBy: "ScrollView(showsIndicators: false)").count - 1
                if scrolls != hidden { issues.append("\(name) 存在未隐藏滚动条的 ScrollView") }
            }
            for (literal, message) in timerIssues where text.contains(literal) {
                issues.append("\(name) \(message)")
            }
            if text.contains("TimelineView(.periodic"), !["DayTimeRailView.swift", "FocusPanelView.swift"].contains(name) {
                issues.append("\(name) 出现周期性 TimelineView")
            }
            #expect(issues.isEmpty, "\(path): \(issues.joined(separator: "；"))")
        }
    }

    @Test func manifestAndDataSafety() throws {
        let manifest = try String(contentsOf: Self.root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(!manifest.contains(".package("), "Package.swift 不得引入第三方依赖")

        for (_, name, _, text) in Self.sources where text.contains("DataStore()") {
            #expect(name == "AppDelegate.swift", "\(name) 用了 DataStore()：会读写真实数据文件")
        }
        let testDir = Self.root.appendingPathComponent("test/unit")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: testDir.path)) ?? [] where name.hasSuffix(".swift") {
            guard name != "ArchitectureTests.swift",
                  let text = try? String(contentsOf: testDir.appendingPathComponent(name), encoding: .utf8) else { continue }
            #expect(!text.contains("DataStore()"), "\(name) 用了 DataStore()：测试要用临时目录或预览数据")
        }
        for script in ["acceptance.sh", "run-all.sh"] {
            let text = try String(contentsOf: Self.root.appendingPathComponent("test/\(script)"), encoding: .utf8)
            let code = text.split(separator: "\n").filter {
                !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") && !$0.contains("$root")
            }
            #expect(!code.contains { $0.contains("data/mycalendar") || $0.contains("\"backups") || $0.contains(" backups/") },
                    "test/\(script) 直接引用了真实数据目录")
            #expect(!code.contains { $0.contains("pkill") || $0.contains("open ") },
                    "test/\(script) 不得关闭或启动真实 App")
        }
    }

    @Test func dependenciesPointDown() {
        func declared(in layers: Set<String>) -> Set<String> {
            var types: Set<String> = []
            for file in Self.sources where layers.contains(file.layer) {
                for keyword in ["class ", "struct ", "enum ", "protocol "] {
                    var search = file.text.startIndex..<file.text.endIndex
                    while let range = file.text.range(of: keyword, range: search) {
                        let name = file.text[range.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                        if let first = name.first, first.isUppercase { types.insert(String(name)) }
                        search = range.upperBound..<file.text.endIndex
                    }
                }
            }
            return types
        }
        let appTypes = declared(in: ["App", "Views"])
        let stateTypes = declared(in: ["State"])
        let pureImports: Set<String> = ["Foundation", "CoreGraphics"]
        for (_, name, layer, text) in Self.sources {
            let forbidden: Set<String>
            switch layer {
            case "Logic": forbidden = appTypes.union(stateTypes)
            case "State": forbidden = appTypes
            default: continue
            }
            let identifiers = Set(text.matches(of: /[A-Za-z0-9_]+/).map { String($0.output) })
            for type in forbidden.intersection(identifiers) {
                #expect(Bool(false), "\(name)（下层）引用了上层类型 \(type)")
            }
            if layer == "Logic" {
                for match in text.matches(of: /(?m)^import\s+(\w+)/) {
                    let module = String(match.1)
                    #expect(pureImports.contains(module), "纯逻辑层 \(name) 引入了 \(module)")
                }
            }
        }
    }
}
