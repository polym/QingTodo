// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QingCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "QingCore", targets: ["QingCore"]),
    ],
    targets: [
        .target(name: "QingCore"),
        .testTarget(name: "QingCoreTests", dependencies: ["QingCore"]),
    ]
)
