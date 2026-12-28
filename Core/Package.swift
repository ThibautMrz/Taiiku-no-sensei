// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SenseiCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SenseiCore", targets: ["SenseiCore"])
    ],
    targets: [
        .target(name: "SenseiCore"),
        .testTarget(name: "SenseiCoreTests", dependencies: ["SenseiCore"]),
    ],
    swiftLanguageModes: [.v6]
)
