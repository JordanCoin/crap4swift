// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "crap4swift",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "CrapCore", targets: ["CrapCore"]),
        .library(name: "CrapSyntax", targets: ["CrapSyntax"]),
        .executable(name: "crap4swift", targets: ["crap4swift"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "600.0.0"..<"703.0.0"),
    ],
    targets: [
        // Pure logic: models, CRAP score, merge join, missing policy, gate,
        // and coverage parsers. No external dependencies — builds & tests offline.
        .target(name: "CrapCore"),
        .testTarget(name: "CrapCoreTests", dependencies: ["CrapCore"]),

        // SwiftSyntax-backed cyclomatic-complexity visitor. Isolated so a
        // swift-syntax fetch/build issue never blocks the pure core above.
        .target(
            name: "CrapSyntax",
            dependencies: [
                "CrapCore",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
            ]
        ),
        .testTarget(name: "CrapSyntaxTests", dependencies: ["CrapSyntax"]),

        // The CLI: gathers source, loads coverage, scores, reports, gates.
        .executableTarget(
            name: "crap4swift",
            dependencies: ["CrapCore", "CrapSyntax"]
        ),
    ]
)
