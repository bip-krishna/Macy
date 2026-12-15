// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Macy",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Macy", targets: ["Macy"])],
    targets: [
        .target(name: "StorageKit"),
        .executableTarget(name: "Macy", dependencies: ["StorageKit"],
                          swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "MacyTests", dependencies: ["Macy"]),
        .testTarget(name: "StorageKitTests", dependencies: ["StorageKit"])
    ]
)
