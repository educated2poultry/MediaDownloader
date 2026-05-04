// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MediaDownloader",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(
            name: "MediaDownloader",
            targets: ["MediaDownloader"]
        )
    ],
    targets: [
        .executableTarget(
            name: "MediaDownloader",
            path: "Sources/MediaDownloader",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
