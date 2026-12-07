// swift-tools-version: 6.0
import PackageDescription;

let package = Package(
    name: "Chronos",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Chronos", targets: ["Chronos"])
    ],
    targets: [
        .executableTarget(
            name: "Chronos",
            path: "Sources/Chronos",
            swiftSettings: [
                // The SwiftData SDK ships a cross-import overlay that pulls in
                // `_SwiftData_SwiftUI` (which declares `@Query`). The overlay is only
                // enabled by default in Apple's toolchain, so enable it explicitly.
                .unsafeFlags(["-Xfrontend", "-enable-cross-import-overlays"])
            ]
        ),
        .testTarget(
            name: "ChronosTests",
            dependencies: ["Chronos"],
            path: "Tests/ChronosTests"
        )
    ],
    swiftLanguageModes: [.v5]
);
