// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "OffworkPet",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "OffworkCore", targets: ["OffworkCore"]),
        .executable(name: "OffworkPet", targets: ["OffworkPet"]),
    ],
    targets: [
        .target(name: "OffworkCore"),
        .executableTarget(
            name: "OffworkPet",
            dependencies: ["OffworkCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // CLT 环境没有 XCTest / Swift Testing 模块，用可执行 target 跑自写断言
        .executableTarget(name: "OffworkCoreTests", dependencies: ["OffworkCore"]),
    ]
)
