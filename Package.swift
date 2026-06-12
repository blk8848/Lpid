// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "Lpid",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(name: "Lpid")
    ]
)
