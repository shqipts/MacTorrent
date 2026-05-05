// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTorrent",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MacTorrent", targets: ["MacTorrent"])
    ],
    targets: [
        .executableTarget(
            name: "MacTorrent",
            path: "Sources/MacTorrent"
        ),
        .testTarget(
            name: "MacTorrentTests",
            dependencies: ["MacTorrent"]
        )
    ]
)
