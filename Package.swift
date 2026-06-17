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
        // The compiled Rust staticlib + C headers, as an XCFramework, fetched from the GitHub
        // release. The asset must be the exact zip that produced this checksum (re-zipping is
        // not byte-stable). Regenerate both with `scripts/build-xcframework.sh`.
        //
        // Local development against an unreleased build: comment this out and use
        //   .binaryTarget(name: "OpaqueSwiftFFI", path: "OpaqueSwift.xcframework"),
        .binaryTarget(
            name: "OpaqueSwiftFFI",
            url: "https://github.com/cvwright/opaque-swift/releases/download/v0.1.0/OpaqueSwift.xcframework.zip",
            checksum: "adcd33ec36889381623bc06ba02d17ded857bb3e978a778da58250f416e017a0"
        ),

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
