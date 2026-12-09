// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyCalendar",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FeatureKit", path: "features/FeatureKit"),
    ]
)
