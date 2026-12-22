// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Apex",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "RacingCore"),
        .executableTarget(name: "Apex", dependencies: ["RacingCore"], resources: [.copy("Scene.metal"), .copy("Surfaces.rgba"), .copy("HireKart.mesh"), .copy("Paddock"), .copy("Terrain")]),
        .testTarget(name: "RacingCoreTests", dependencies: ["RacingCore", "Apex"])
    ]
)
