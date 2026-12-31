// swift-tools-version: 6.0
import PackageDescription

// El COM de OLE Drag & Drop y UIA de AtomicKit solo está en Windows.
#if os(Windows)
let windowsExtras: [Target.Dependency] = [.product(name: "CAtomicKitWin", package: "AtomicKit")]
#else
let windowsExtras: [Target.Dependency] = []
#endif

let package = Package(
    name: "AtomicUI",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "AtomicUI", targets: ["AtomicUI"]),
    ],
    dependencies: [
        .package(path: "../AtomicGraph/bindings/swift"),
        .package(path: "../AtomicCore"),
        .package(path: "../AtomicRender"),
        .package(path: "../AtomicKit"),
        .package(path: "../AtomicGraphics"),
    ],
    targets: [
        .target(
            name: "AtomicUI",
            dependencies: [
                .product(name: "AtomicGraph", package: "swift"),
                .product(name: "AtomicCore", package: "AtomicCore"),
                .product(name: "AtomicCombine", package: "AtomicCore"),
                .product(name: "AtomicRender", package: "AtomicRender"),
                .product(name: "AtomicKit", package: "AtomicKit"),
                .product(name: "AtomicUniformTypeIdentifiers", package: "AtomicKit"),
                .product(name: "AtomicCoreTransferable", package: "AtomicKit"),
                .product(name: "AtomicFoundationAdditions", package: "AtomicCore"),
                .product(name: "AtomicAccessibility", package: "AtomicCore"),
                .product(name: "AtomicSymbols", package: "AtomicCore"),
                .product(name: "AtomicDeveloperToolsSupport", package: "AtomicCore"),
                .product(name: "AtomicGraphics", package: "AtomicGraphics"),
            ] + windowsExtras
        ),
        .testTarget(
            name: "AtomicUITests",
            dependencies: ["AtomicUI"]
        ),
    ]
)
