// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AtomicUI",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "AtomicUI", targets: ["AtomicUI"]),
    ],
    dependencies: [
        .package(path: "../AtomicGraph/bindings/swift"),
        .package(path: "../AtomicCore"),
        .package(path: "../AtomicKit"),
    ],
    targets: [
        .target(
            name: "AtomicUI",
            dependencies: [
                .product(name: "AtomicGraph", package: "swift"),
                .product(name: "AtomicCore", package: "AtomicCore"),
                .product(name: "AtomicKit", package: "AtomicKit"),
            ]
        ),
        .testTarget(
            name: "AtomicUITests",
            dependencies: ["AtomicUI"]
        ),
    ]
)
