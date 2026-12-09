#!/usr/bin/env swift
import AppKit
import CoreGraphics

guard CommandLine.arguments.count == 2, let pid = Int(CommandLine.arguments[1]) else {
    print("WINDOW_CHECK FAIL: 需要测试进程 PID")
    exit(1)
}
let expected = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
guard let window = list.first(where: { ($0[kCGWindowOwnerPID as String] as? Int) == pid }) else {
    print("WINDOW_CHECK FAIL: 未找到屏幕上的 MyCalendar 窗口（可能不在当前 Space）")
    exit(1)
}
let layer = window[kCGWindowLayer as String] as? Int ?? 0
let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
let (x, y) = (bounds["X"] as? Double ?? 0, bounds["Y"] as? Double ?? 0)
let (width, height) = (bounds["Width"] as? Double ?? 0, bounds["Height"] as? Double ?? 0)
guard layer == expected else {
    print("WINDOW_CHECK FAIL: layer=\(layer) 期望=\(expected)")
    exit(2)
}
guard width >= 300, height >= 300 else {
    print("WINDOW_CHECK FAIL: 窗口过小 \(width)x\(height)")
    exit(3)
}

let primary = NSScreen.screens[0]
let visible = primary.visibleFrame
let (rightGap, topGap) = (visible.maxX - (x + width), y - (primary.frame.maxY - visible.maxY))
print(String(format: "WINDOW_CHECK OK: layer=%d size=%dx%d right_gap=%.1f top_gap=%.1f",
             layer, Int(width), Int(height), rightGap, topGap))
