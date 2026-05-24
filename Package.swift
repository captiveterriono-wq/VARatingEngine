// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VARatingEngine",
    platforms: [
        .iOS(.v17), .macOS(.v14)
    ],
    products: [
        .library(name: "VARatingEngine", targets: ["VARatingEngine"]),
    ],
    targets: [
        .target(name: "VARatingEngine"),
        .testTarget(name: "VARatingEngineTests", dependencies: ["VARatingEngine"]),
    ]
)
