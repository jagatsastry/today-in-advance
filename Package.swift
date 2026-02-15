// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "TodayAtAdvance",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TodayAtAdvance",
            path: "Sources/TodayAtAdvance",
            exclude: ["App/Info.plist", "App/TodayAtAdvance.entitlements"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/TodayAtAdvance/App/Info.plist",
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__entitlements",
                    "-Xlinker", "Sources/TodayAtAdvance/App/TodayAtAdvance.entitlements",
                ]),
            ]
        ),
        .testTarget(
            name: "TodayAtAdvanceTests",
            dependencies: ["TodayAtAdvance"],
            path: "Tests/TodayAtAdvanceTests"
        ),
    ]
)
