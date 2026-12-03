// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LifeCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LifeCore", targets: ["LifeCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.0.0")
    ],
    targets: [
        .target(name: "LifeCore", dependencies: [.product(name: "GRDB", package: "GRDB.swift")]),
        .testTarget(name: "LifeCoreTests", dependencies: ["LifeCore"])
    ]
)
