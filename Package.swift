// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MyWrite",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "MyWriteCore",
            targets: ["MyWriteCore"]
        ),
        .executable(
            name: "MyWrite",
            targets: ["MyWrite"]
        )
    ],
    targets: [
        .target(
            name: "MyWriteCore",
            path: "Sources/MyWriteCore"
        ),
        .executableTarget(
            name: "MyWrite",
            dependencies: ["MyWriteCore"],
            path: "Sources/MyWrite"
        ),
        .testTarget(
            name: "MyWriteCoreTests",
            dependencies: ["MyWriteCore"],
            path: "Tests/MyWriteCoreTests"
        )
    ]
)
