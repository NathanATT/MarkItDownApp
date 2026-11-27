// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MarkItDownApp",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "MarkItDownApp",
            path: "Sources/MarkItDownApp"
        )
    ]
)
