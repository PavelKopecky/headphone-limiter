// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "HeadphoneLimiter",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "HeadphoneLimiter", path: "Sources/HeadphoneLimiter")
    ]
)
