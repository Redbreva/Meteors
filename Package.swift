// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Meteors",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MeteorsCore", targets: ["MeteorsCore"]),
        .executable(name: "MeteorsApp", targets: ["MeteorsApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/Redbreva/BBCGameKit.git", from: "1.1.1"),
    ],
    targets: [
        .target(
            name: "MeteorsCore",
            dependencies: [
                .product(name: "BBCHighScores", package: "BBCGameKit"),
            ],
            path: "Sources/MeteorsCore"
        ),
        .executableTarget(
            name: "MeteorsApp",
            dependencies: [
                "MeteorsCore",
                .product(name: "BBCController", package: "BBCGameKit"),
                .product(name: "BBCFrame", package: "BBCGameKit"),
                .product(name: "BBCIconMask", package: "BBCGameKit"),
                .product(name: "BBCAppShell", package: "BBCGameKit"),
            ],
            path: "Sources/MeteorsApp"
        ),
        .testTarget(
            name: "MeteorsCoreTests",
            dependencies: [
                "MeteorsCore",
                .product(name: "BBCController", package: "BBCGameKit"),
            ],
            path: "Tests/MeteorsCoreTests"
        ),
    ]
)
