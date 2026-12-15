import AppKit

@MainActor
enum ModuleApp: String, CaseIterable {
    case travel
    case album
    case books
    case research

    static let themeNotification = Notification.Name("MyCalendar.module.theme")
    private static let bundlePrefix = "com.xiaoqinfan.mycalendar."

    var title: String {
        switch self {
        case .travel: "旅行"
        case .album: "暗房"
        case .books: "书房"
        case .research: "科研"
        }
    }

    var bundleName: String { rawValue.capitalized }
    var bundleIdentifier: String { Self.bundlePrefix + rawValue }

    static var current: ModuleApp? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        return allCases.first { $0.bundleIdentifier == id }
    }

    static func style(in arguments: [String]) -> VisualStyle? {
        guard let index = arguments.firstIndex(of: "--style"), arguments.indices.contains(index + 1) else { return nil }
        return VisualStyle(rawValue: arguments[index + 1])
    }

    static func postTheme(_ style: VisualStyle) {
        DistributedNotificationCenter.default().post(name: themeNotification, object: style.rawValue, userInfo: nil)
    }

    private var bundleURL: URL {
        Bundle.main.bundleURL.resolvingSymlinksInPath()
            .appendingPathComponent("Contents/Applications/\(bundleName).app")
    }

    func launch(style: VisualStyle) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = ["--style", style.rawValue]
        configuration.activates = true
        Self.postTheme(style)
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration) { _, _ in }
    }
}

@MainActor var retainedModuleDelegate: ModuleAppDelegate?
