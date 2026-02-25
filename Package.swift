// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "TodayInAdvance",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TodayInAdvance",
            path: "Sources/TodayInAdvance",
            exclude: ["App/Info.plist", "App/TodayInAdvance.entitlements"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/TodayInAdvance/App/Info.plist",
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__entitlements",
                    "-Xlinker", "Sources/TodayInAdvance/App/TodayInAdvance.entitlements",
                ]),
            ]
        ),
        .testTarget(
            name: "TodayInAdvanceTests",
            dependencies: ["TodayInAdvance"],
            path: "Tests/TodayInAdvanceTests"
        ),
    ]
)
