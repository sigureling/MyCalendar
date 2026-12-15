import AppKit

@MainActor
enum MainMenu {
    static func make() -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "设置…", action: #selector(AppDelegate.showPreferences(_:)), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 MyCalendar", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 MyCalendar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(item(appMenu))
        main.addItem(item(editMenu(undoable: true)))

        return main
    }

    static func makeModule(title: String) -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "隐藏 \(title)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 \(title)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(item(appMenu))
        main.addItem(item(editMenu(undoable: false)))

        return main
    }

    private static func editMenu(undoable: Bool) -> NSMenu {
        let editMenu = NSMenu(title: "编辑")
        if undoable {
            editMenu.addItem(withTitle: "撤销", action: #selector(CalendarWindow.undo(_:)), keyEquivalent: "z")
            editMenu.addItem(withTitle: "重做", action: #selector(CalendarWindow.redo(_:)), keyEquivalent: "Z")
            editMenu.addItem(.separator())
        }
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        return editMenu
    }

    private static func item(_ submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = submenu
        return item
    }
}
