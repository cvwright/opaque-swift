use opaque_ke::{
    ClientLogin, ClientLoginFinishParameters, ClientRegistration,
    ClientRegistrationFinishParameters, CredentialResponse, RegistrationResponse,
};

use crate::cipher_suite::DefaultCipherSuite;
use crate::errors::OpaqueError;

// All protocol messages cross the FFI as raw bytes, serialized with opaque-ke's `serialize()`
// — the exact wire format opaque-snake's server speaks. The intermediate client state is
// likewise serialized to bytes (rather than held as an opaque handle, as the PyO3 version
// does), so the Swift `OpaqueClient` protocol can carry it as a plain `Data` blob between the
// start and finish of each flow.

/// Output of `start_registration` / `start_login`: the message to send to the server, plus the
/// serialized client state to feed back into the matching `finish_*` call.
#[derive(uniffi::Record)]
pub struct StartResult {
    pub request: Vec<u8>,
    pub state: Vec<u8>,
}

/// Output of `finish_registration`.
#[derive(uniffi::Record)]
pub struct RegistrationFinish {
    pub upload: Vec<u8>,     // RegistrationUpload — send to server
    pub export_key: Vec<u8>, // 64 bytes — derive the credential-wrapping key
}

/// Output of `finish_login`.
#[derive(uniffi::Record)]
pub struct LoginFinish {
    pub finalization: Vec<u8>, // CredentialFinalization — send to server
    pub export_key: Vec<u8>,   // 64 bytes — unwrap the stored credentials
    pub session_key: Vec<u8>,  // OPAQUE session key (unused by recovery, returned for parity)
}

/// Stateless OPAQUE client. Client-side only — no server half (the server stays Python via
/// opaque-snake). Cipher suite is fixed to [`DefaultCipherSuite`].
#[derive(uniffi::Object)]
pub struct OpaqueClient;

#[uniffi::export]
impl OpaqueClient {
    #[uniffi::constructor]
    pub fn new() -> Self {
        Self
    }

    /// Begin registration. Returns the `RegistrationRequest` and the client state.
    pub fn start_registration(&self, password: String) -> Result<StartResult, OpaqueError> {
        let mut rng = rand::thread_rng();
        let result = ClientRegistration::<DefaultCipherSuite>::start(&mut rng, password.as_bytes())
            .map_err(|e| OpaqueError::Protocol { message: e.to_string() })?;
        Ok(StartResult {
            request: result.message.serialize().to_vec(),
            state: result.state.serialize().to_vec(),
        })
    }

    /// Complete registration against the server's `RegistrationResponse`.
    pub fn finish_registration(
        &self,
        password: String,
        state: Vec<u8>,
        response: Vec<u8>,
    ) -> Result<RegistrationFinish, OpaqueError> {
        let mut rng = rand::thread_rng();
        let state = ClientRegistration::<DefaultCipherSuite>::deserialize(&state)
            .map_err(|e| OpaqueError::Serialization { message: e.to_string() })?;
        let response = RegistrationResponse::<DefaultCipherSuite>::deserialize(&response)
            .map_err(|e| OpaqueError::Serialization { message: e.to_string() })?;

        let result = state
            .finish(
                &mut rng,
                password.as_bytes(),
                response,
                ClientRegistrationFinishParameters::default(),
            )
            .map_err(|e| OpaqueError::Protocol { message: e.to_string() })?;

        Ok(RegistrationFinish {
            upload: result.message.serialize().to_vec(),
            export_key: result.export_key.to_vec(),
        })
    }

    /// Begin login. Returns the `CredentialRequest` and the client state.
    pub fn start_login(&self, password: String) -> Result<StartResult, OpaqueError> {
        let mut rng = rand::thread_rng();
        let result = ClientLogin::<DefaultCipherSuite>::start(&mut rng, password.as_bytes())
            .map_err(|e| OpaqueError::Protocol { message: e.to_string() })?;
        Ok(StartResult {
            request: result.message.serialize().to_vec(),
            state: result.state.serialize().to_vec(),
        })
    }

    /// Complete login against the server's `CredentialResponse`. A wrong password surfaces as
    /// [`OpaqueError::Authentication`].
    pub fn finish_login(
        &self,
        password: String,
        state: Vec<u8>,
        response: Vec<u8>,
    ) -> Result<LoginFinish, OpaqueError> {
        let mut rng = rand::thread_rng();
        let state = ClientLogin::<DefaultCipherSuite>::deserialize(&state)
            .map_err(|e| OpaqueError::Serialization { message: e.to_string() })?;
        let response = CredentialResponse::<DefaultCipherSuite>::deserialize(&response)
            .map_err(|e| OpaqueError::Serialization { message: e.to_string() })?;

        let result = state
            .finish(
                &mut rng,
                password.as_bytes(),
                response,
                ClientLoginFinishParameters::default(),
            )
            .map_err(|_| OpaqueError::Authentication)?;

        Ok(LoginFinish {
            finalization: result.message.serialize().to_vec(),
            export_key: result.export_key.to_vec(),
            session_key: result.session_key.to_vec(),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    // Smoke test: exercises the cipher suite end of the start flows (OPRF blind + state
    // serialize). Full register/login + export_key interop needs a server (opaque-snake) and
    // lives in the Swift e2e suite. Run with: cargo test
    #[test]
    fn start_flows_produce_serialized_messages_and_state() {
        let client = OpaqueClient::new();

        let reg = client.start_registration("hunter2".into()).unwrap();
        assert!(!reg.request.is_empty());
        assert!(!reg.state.is_empty());

        let login = client.start_login("hunter2".into()).unwrap();
        assert!(!login.request.is_empty());
        assert!(!login.state.is_empty());
    }
}
