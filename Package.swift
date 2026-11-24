// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SAGUI",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "SAGUI", targets: ["SAGUI"]),
    ],
    dependencies: [
        .package(path: "../AttributeGraph"),
        .package(path: "../SwiftUICore"),
        .package(path: "../AppKit"),
    ],
    targets: [
        .target(
            name: "SAGUI",
            dependencies: [
                .product(name: "SwiftAttributeGraph", package: "AttributeGraph"),
                .product(name: "SAGCore", package: "SwiftUICore"),
                .product(name: "WinAppKit", package: "AppKit"),
            ]
        ),
        .testTarget(
            name: "SAGUITests",
            dependencies: ["SAGUI"]
        ),
    ]
)
