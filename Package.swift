// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LumaGrab",
    platforms: [.macOS(.v14)],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "LumaGrab",
            path: "Sources/LumaGrab",
            resources: [
                .process("Resources/MenuBarIcon.png"),
                .process("Resources/AppIcon.icns")
            ]
        )
    ]
)
