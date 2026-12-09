// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyCalendar",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FeatureKit", path: "features/FeatureKit"),
        .target(name: "NotesFeature", dependencies: ["FeatureKit"], path: "features/NotesFeature"),
        .testTarget(name: "NotesFeatureTests", dependencies: ["NotesFeature"], path: "test/notes"),
    ]
)
