//
//  ContractAddressRegisterTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

@testable import Flow
import Testing

@Suite("ContractAddressRegister import resolution")
struct ContractAddressRegisterTests {
    @Test("Replaces the whole address token without doubling the prefix")
    func replacesToken() {
        let register = ContractAddressRegister()
        register.setAddress("0x7e60df042a9c0868", for: "FlowToken", on: .testnet)
        let out = register.resolveImports(in: "import FlowToken from 0x01\n", for: .testnet)
        #expect(out == "import FlowToken from 0x7e60df042a9c0868\n")
    }

    @Test("Adds the 0x prefix when the stored address lacks one")
    func normalizesPrefix() {
        let register = ContractAddressRegister()
        register.setAddress("7e60df042a9c0868", for: "FlowToken", on: .testnet)
        let out = register.resolveImports(in: "import FlowToken from 0xFLOWTOKEN", for: .testnet)
        #expect(out == "import FlowToken from 0x7e60df042a9c0868")
    }

    @Test("Resolves several imports and leaves similarly named contracts alone")
    func multipleAndBoundaries() {
        let register = ContractAddressRegister()
        register.setAddress("0x7e60df042a9c0868", for: "FlowToken", on: .testnet)
        register.setAddress("0x9a0766d93b6608b7", for: "FungibleToken", on: .testnet)
        let script = """
        import FungibleToken from 0x01
        import FlowToken from 0x02
        import FlowTokenExtras from 0x03
        """
        let out = register.resolveImports(in: script, for: .testnet)
        #expect(out.contains("import FungibleToken from 0x9a0766d93b6608b7"))
        #expect(out.contains("import FlowToken from 0x7e60df042a9c0868"))
        #expect(out.contains("import FlowTokenExtras from 0x03"))
    }

    @Test("Returns the script unchanged for a chain with no addresses")
    func unknownChain() {
        let register = ContractAddressRegister()
        register.setAddress("0x7e60df042a9c0868", for: "FlowToken", on: .testnet)
        let script = "import FlowToken from 0x01\n"
        #expect(register.resolveImports(in: script, for: .mainnet) == script)
    }
}
