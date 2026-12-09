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
        .testTarget(name: "PaperRecFeatureTests", dependencies: ["PaperRecFeature"], path: "test/paperrec"),
        .testTarget(name: "AlbumFeatureTests", dependencies: ["AlbumFeature"], path: "test/album"),
        .testTarget(name: "NotesFeatureTests", dependencies: ["NotesFeature"], path: "test/notes"),
        .testTarget(name: "TravelFeatureTests", dependencies: ["TravelFeature"], path: "test/travel",
                    swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
