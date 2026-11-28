// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PropertyListConfiguration",
    platforms: [.iOS(.v18), .macOS(.v15), .tvOS(.v18), .watchOS(.v11), .visionOS(.v2)],
    products: [
        .library(name: "PropertyListConfiguration", targets: ["PropertyListConfiguration"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.2.1"),
    ],
    targets: [
        .target(
            name: "PropertyListConfiguration",
            dependencies: [
                .product(name: "Configuration", package: "swift-configuration"),
            ]
        ),
        .testTarget(
            name: "PropertyListConfigurationTests",
            dependencies: ["PropertyListConfiguration"]
        ),
    ]
)
