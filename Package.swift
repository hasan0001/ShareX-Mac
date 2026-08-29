// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShareXMac",
    platforms: [.macOS(.v14)],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "ShareXMac",
            path: "Sources/ShareXMac",
            resources: [
                .process("Resources/MenuBarIcon.png"),
                .process("Resources/AppIcon.icns")
            ]
        )
    ]
)
