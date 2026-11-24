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
    ],
    targets: [
        .target(
            name: "SAGUI",
            dependencies: [
                .product(name: "SwiftAttributeGraph", package: "AttributeGraph"),
                .product(name: "SAGCore", package: "SwiftUICore"),
            ]
        ),
        .testTarget(
            name: "SAGUITests",
            dependencies: ["SAGUI"]
        ),
    ]
)
