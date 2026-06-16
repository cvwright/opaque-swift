use opaque_ke::CipherSuite;

/// Default cipher suite using Ristretto255 curve with Argon2 key stretching.
///
/// IDENTICAL to opaque-snake's `DefaultCipherSuite` (../opaque-snake/src/cipher_suite.rs).
/// This is the interop contract: change anything here and `export_key` diverges from the
/// server, breaking credential unwrap. Argon2 uses DEFAULT params (never customized) — do
/// not pass tuned Argon2 parameters anywhere.
pub struct DefaultCipherSuite;

impl CipherSuite for DefaultCipherSuite {
    type OprfCs = opaque_ke::Ristretto255;
    type KeyExchange = opaque_ke::TripleDh<opaque_ke::Ristretto255, sha2::Sha512>;
    type Ksf = opaque_ke::argon2::Argon2<'static>;
}
