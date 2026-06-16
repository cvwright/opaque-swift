//! OPAQUE client with UniFFI Swift bindings.
//!
//! A client-side-only wrapper around `opaque-ke`, cipher-suite-compatible with the Python
//! `opaque-snake` crate so that `export_key` matches byte-for-byte between a Swift client and
//! the Python server. Used by the reeeductio.swift SDK for password-based key recovery.

uniffi::setup_scaffolding!();

mod cipher_suite;
mod client;
mod errors;

pub use client::{LoginFinish, OpaqueClient, RegistrationFinish, StartResult};
pub use errors::OpaqueError;
