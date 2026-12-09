// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyCalendar",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FeatureKit", path: "features/FeatureKit"),
        .target(name: "NotesFeature", dependencies: ["FeatureKit"], path: "features/NotesFeature"),
        .target(name: "PaperRecFeature", dependencies: ["FeatureKit", "NotesFeature"], path: "features/PaperRecFeature"),
        .target(name: "AlbumFeature", dependencies: ["FeatureKit"], path: "features/AlbumFeature"),
        .target(name: "TravelFeature", dependencies: ["FeatureKit"], path: "features/TravelFeature",
                swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "BookFeature", dependencies: ["FeatureKit"], path: "features/BookFeature"),
        .target(name: "MyCalCore", dependencies: ["FeatureKit", "PaperRecFeature", "AlbumFeature", "TravelFeature", "BookFeature"], path: "src"),
        .testTarget(name: "PaperRecFeatureTests", dependencies: ["PaperRecFeature"], path: "test/paperrec"),
        .testTarget(name: "AlbumFeatureTests", dependencies: ["AlbumFeature"], path: "test/album"),
        .testTarget(name: "NotesFeatureTests", dependencies: ["NotesFeature"], path: "test/notes"),
        .testTarget(name: "BookFeatureTests", dependencies: ["BookFeature"], path: "test/books"),
        .testTarget(name: "TravelFeatureTests", dependencies: ["TravelFeature"], path: "test/travel",
                    swiftSettings: [.swiftLanguageMode(.v5)]),

        .executableTarget(name: "MyCalendar", dependencies: ["MyCalCore"], path: "app"),

        .testTarget(name: "MyCalCoreTests", dependencies: ["MyCalCore"], path: "test/unit"),
    ]
)
