// swift-tools-version: 5.9
import PackageDescription

#if os(Windows)
let executableName = "TableSketchCore"
#else
let executableName = "TableSketch"
#endif

let package = Package(
    name: "TableSketch",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: executableName, targets: [executableName]),
        .library(name: "DiagramCore", targets: ["DiagramCore"])
    ],
    targets: [
        .target(name: "DiagramCore"),
        .executableTarget(name: executableName, dependencies: ["DiagramCore"]),
        .testTarget(name: "DiagramCoreTests", dependencies: ["DiagramCore"])
    ]
)
