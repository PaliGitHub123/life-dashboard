// swift-tools-version: 5.10
import PackageDescription
import Foundation

// Windows development only: set SQLITE3_LIB_DIR to a directory that
// contains sqlite3.lib (for example an import library for winsqlite3.dll)
// so the test executable can link. On macOS this stays empty.
let sqlite3LibDir = ProcessInfo.processInfo.environment["SQLITE3_LIB_DIR"]

var linkerSettings: [LinkerSetting] = []
if let sqlite3LibDir {
    linkerSettings.append(.unsafeFlags(["-L\(sqlite3LibDir)"]))
}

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
        .target(name: "LifeCore", dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
                linkerSettings: linkerSettings),
        .testTarget(name: "LifeCoreTests", dependencies: ["LifeCore"], linkerSettings: linkerSettings)
    ]
)
