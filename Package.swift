// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TokenBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "TokenBarApp", targets: ["TokenBarApp"]),
        .library(name: "TokenBarCore", targets: ["TokenBarCore"])
    ],
    targets: [
        .target(
            name: "TokenBarCore",
            dependencies: []
        ),
        .executableTarget(
            name: "TokenBarApp",
            dependencies: ["TokenBarCore"]
        ),
        .testTarget(
            name: "TokenBarCoreTests",
            dependencies: ["TokenBarCore"]
        ),
        .testTarget(
            name: "TokenBarAppTests",
            dependencies: ["TokenBarApp", "TokenBarCore"]
        )
    ]
)
