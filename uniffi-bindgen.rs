// Standalone UniFFI bindgen entry point. Invoked by scripts/build-xcframework.sh as:
//   cargo run --bin uniffi-bindgen -- generate --library <staticlib> --language swift --out-dir <dir>
fn main() {
    uniffi::uniffi_bindgen_main()
}
