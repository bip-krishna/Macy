// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Mochi",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Mochi", targets: ["Mochi"])],
    targets: [
        .target(name: "StorageKit"),
        .executableTarget(name: "Mochi", dependencies: ["StorageKit"],
                          swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "StorageKitTests", dependencies: ["StorageKit"])
    ]
)
