// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SaveCore",
    platforms: [.iOS("26.0")],
    products: [.library(name: "SaveCore", targets: ["SaveCore"])],
    targets: [
        .target(name: "SaveCore"),
        .testTarget(name: "SaveCoreTests", dependencies: ["SaveCore"])
    ]
)
