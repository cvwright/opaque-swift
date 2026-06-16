# opaque-swift

OPAQUE client with UniFFI Swift bindings, for the [reeeductio.swift](../reeeductio.swift) SDK's
password-based key recovery.

A thin, **client-side-only** wrapper around [`opaque-ke`](https://crates.io/crates/opaque-ke),
deliberately cipher-suite-identical to the Python [`opaque-snake`](../opaque-snake) crate so that
OPAQUE's `export_key` matches byte-for-byte between a Swift client and the Python server. The
server half stays in Python; this crate never needs it.

## Cipher suite (the interop contract)

```rust
type OprfCs      = Ristretto255;
type KeyExchange = TripleDh<Ristretto255, Sha512>;
type Ksf         = Argon2<'static>;   // DEFAULT params — never customized
```

- `opaque-ke` is pinned with `=4.1.0-pre.1` (exact), matching opaque-snake's lockfile. A bare
  `4.1.0-pre.1` requirement would also admit `pre.2+`, which can change protocol bytes.
- `Cargo.lock` is committed and must keep `opaque-ke 4.1.0-pre.1`, `argon2 0.5.3`,
  `curve25519-dalek 4.1.3`, `sha2 0.10.9`, `voprf 0.5.0`. If resolution drifts:
  `cargo update -p opaque-ke --precise 4.1.0-pre.1`.
- **Do not pass tuned Argon2 parameters anywhere.** Interop is guaranteed structurally by using
  the same crate versions + default KSF, not by hardcoding `m`/`t`/`p`.

## API

```swift
let client = OpaqueClient()

// Registration
let s = try client.startRegistration(password: pw)          // StartResult { request, state }
let r = try client.finishRegistration(password: pw, state: s.state, response: serverResp)
//   -> RegistrationFinish { upload, exportKey }

// Login
let s = try client.startLogin(password: pw)                 // StartResult { request, state }
let l = try client.finishLogin(password: pw, state: s.state, response: serverResp)
//   -> LoginFinish { finalization, exportKey, sessionKey }
```

`exportKey` is 64 bytes. Errors surface as `OpaqueError.{protocol,authentication,serialization}`;
a wrong password on `finishLogin` is `OpaqueError.authentication`.

## Building the XCFramework

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios \
    aarch64-apple-darwin x86_64-apple-darwin
scripts/build-xcframework.sh
```

> **tvOS is deferred.** Apple's tvOS targets are Tier 3 — `rustup target add` has no prebuilt
> std for them, so they need `cargo +nightly -Z build-std`. The build script and `Package.swift`
> currently produce iOS + macOS slices only; re-add the tvOS targets/slices and `.tvOS(.v17)`
> when ready.

This cross-compiles the iOS + macOS slices, regenerates the committed Swift wrapper in
`Sources/OpaqueSwift/`, produces `OpaqueSwift.xcframework(.zip)`, and prints the SPM checksum.
For a release, upload the zip to a GitHub release and switch `Package.swift`'s `binaryTarget` to
the url+checksum form.

`cargo test` runs a host-side smoke test of the start flows. Full register/login + `export_key`
interop is exercised by the reeeductio.swift e2e suite against a live opaque-snake server.

## Integrating with reeeductio.swift

The generated `OpaqueClient` already matches the SDK's `OpaqueClient` *protocol* method-for-method
(same names, labels, even camelCased fields). Add `OpaqueSwift` as a package dependency, then drop
a small adapter into the app (or a `canImport(OpaqueSwift)`-gated file in the SDK) to bridge the
two result-type families:

```swift
import OpaqueSwift          // the UniFFI module
import Reeeductio           // the SDK (defines the OpaqueClient protocol)

/// Bridges the UniFFI engine to the SDK's `OpaqueClient` protocol.
struct OpaqueSwiftEngine: Reeeductio.OpaqueClient {
    let inner = OpaqueSwift.OpaqueClient()

    func startRegistration(password: String) throws -> OpaqueStartResult {
        let r = try inner.startRegistration(password: password)
        return .init(request: r.request, state: r.state)
    }
    func finishRegistration(password: String, state: Data, response: Data) throws -> OpaqueRegistrationResult {
        let r = try inner.finishRegistration(password: password, state: state, response: response)
        return .init(upload: r.upload, exportKey: r.exportKey)
    }
    func startLogin(password: String) throws -> OpaqueStartResult {
        let r = try inner.startLogin(password: password)
        return .init(request: r.request, state: r.state)
    }
    func finishLogin(password: String, state: Data, response: Data) throws -> OpaqueLoginResult {
        let r = try inner.finishLogin(password: password, state: state, response: response)
        return .init(finalization: r.finalization, exportKey: r.exportKey, sessionKey: r.sessionKey)
    }
}
```

Then: `try await space.registerOpaque(username:, password:, using: OpaqueSwiftEngine())` and
`Space.login(..., using: OpaqueSwiftEngine())`.

## License

MIT OR Apache-2.0.
