// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RoomyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RoomyCore", targets: ["RoomyCore"])],
    targets: [
        .target(name: "RoomyCore"),
        .testTarget(name: "RoomyCoreTests", dependencies: ["RoomyCore"], resources: [.copy("Vectors")]),
    ]
)
