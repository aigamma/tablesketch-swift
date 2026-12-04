// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TableSketch",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TableSketch", targets: ["TableSketch"]),
        .library(name: "DiagramCore", targets: ["DiagramCore"])
    ],
    targets: [
        .target(name: "DiagramCore"),
        .executableTarget(name: "TableSketch", dependencies: ["DiagramCore"]),
        .testTarget(name: "DiagramCoreTests", dependencies: ["DiagramCore"])
    ]
)
