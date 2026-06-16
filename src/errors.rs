/// Errors surfaced across the FFI boundary. Maps to a Swift `enum OpaqueError: Error`.
///
/// Mirrors opaque-snake's exception hierarchy (Protocol / Authentication / Serialization).
/// `Authentication` is returned specifically when login finish fails — i.e. a wrong password —
/// so the Swift side can distinguish it from a transport/serialization fault.
#[derive(Debug, thiserror::Error, uniffi::Error)]
pub enum OpaqueError {
    #[error("OPAQUE protocol error: {message}")]
    Protocol { message: String },

    #[error("Authentication failed (incorrect password)")]
    Authentication,

    #[error("Serialization error: {message}")]
    Serialization { message: String },
}
