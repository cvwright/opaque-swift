// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpaqueSwift",
    // tvOS deferred — the XCFramework has no tvOS slices yet (Tier 3 / build-std). Re-add
    // .tvOS(.v17) once those slices are built.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OpaqueSwift", targets: ["OpaqueSwift"]),
    ],
    targets: [
        // The compiled Rust staticlib + C headers, as an XCFramework.
        //
        // Local development: run `scripts/build-xcframework.sh`, then use the local path below.
        // Release: replace with the url + checksum form (checksum printed by the build script):
        //
        //   .binaryTarget(
        //       name: "OpaqueSwiftFFI",
        //       url: "https://github.com/cvwright/opaque-swift/releases/download/v0.1.0/OpaqueSwift.xcframework.zip",
        //       checksum: "<printed by build-xcframework.sh>"
        //   ),
        .binaryTarget(name: "OpaqueSwiftFFI", path: "OpaqueSwift.xcframework"),

        // The committed UniFFI-generated Swift wrapper; imports the `opaque_swiftFFI` module.
        .target(
            name: "OpaqueSwift",
            dependencies: ["OpaqueSwiftFFI"],
            path: "Sources/OpaqueSwift",
            // The UniFFI-generated wrapper targets Swift 5 semantics (e.g. a mutable global
            // `initializationResult`), which trips Swift 6's strict-concurrency checks. Pin
            // just this generated target to the Swift 5 language mode.
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "OpaqueSwiftTests", dependencies: ["OpaqueSwift"]),
    ]
)
