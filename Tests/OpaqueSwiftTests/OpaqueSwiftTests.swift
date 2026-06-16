import Testing
import Foundation
@testable import OpaqueSwift

// Runtime smoke test across the FFI boundary: constructs the UniFFI-generated client and runs
// the start flows. Full register/login + export_key interop needs a live opaque-snake server
// and lives in the reeeductio.swift e2e suite.
@Test func startFlowsCrossFFIBoundary() throws {
    let client = OpaqueClient()

    let reg = try client.startRegistration(password: "hunter2")
    #expect(!reg.request.isEmpty)
    #expect(!reg.state.isEmpty)

    let login = try client.startLogin(password: "hunter2")
    #expect(!login.request.isEmpty)
    #expect(!login.state.isEmpty)
}
