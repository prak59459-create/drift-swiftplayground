// swift-tools-version: 6.0
// Models と Engine を Mac / Linux でテストするためのパッケージ。アプリ本体は Drift.swiftpm。
import PackageDescription

let package = Package(
    name: "DriftCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(
            name: "DriftCore",
            path: "Drift.swiftpm",
            exclude: ["Package.swift", "MyApp.swift", "Views"],
            sources: ["Models", "Engine"]
        ),
        .testTarget(name: "DriftCoreTests", dependencies: ["DriftCore"])
    ]
)
