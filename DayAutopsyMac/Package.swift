// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DayAutopsyMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DayAutopsyMac", targets: ["DayAutopsyMac"])
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        .executableTarget(
            name: "DayAutopsyMac",
            dependencies: [
                .product(name: "DayAutopsyCore", package: "Core")
            ],
            path: "Sources/DayAutopsyMac"
        )
    ]
)
