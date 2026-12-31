//
//  FlowContractOverrideTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-31.
//

@testable import Flow
import Testing

@Suite("FlowSystemContracts overrides")
struct FlowContractOverrideTests {
    private let emulatorAddress = "0xf8d6e0586b0a20c7"

    @Test("Resolves FlowCron on the emulator when addresses are supplied")
    func emulatorOverride() throws {
        let src = "import \"FlowCron\"\nimport \"FlowCronUtils\"\nimport \"FlowToken\"\n"
        let out = try FlowSystemContracts.resolveStringImports(
            in: src,
            for: .emulator,
            overrides: ["FlowCron": emulatorAddress, "FlowCronUtils": emulatorAddress]
        )
        #expect(out.contains("import FlowCron from \(emulatorAddress)"))
        #expect(out.contains("import FlowCronUtils from \(emulatorAddress)"))
        #expect(out.contains("import FlowToken from 0x0ae53cb6e3f42a79"))
    }

    @Test("Normalizes a missing prefix and uppercase hex")
    func normalizes() throws {
        let out = try FlowSystemContracts.resolveStringImports(
            in: "import \"FlowCron\"",
            for: .emulator,
            overrides: ["FlowCron": "F8D6E0586B0A20C7"]
        )
        #expect(out == "import FlowCron from \(emulatorAddress)")
    }

    @Test("Rejects malformed override addresses")
    func rejectsInvalid() {
        let bad = ["", "0x", "0xZZ", "0x" + String(repeating: "a", count: 17)]
        for address in bad {
            #expect(throws: (any Error).self) {
                try FlowSystemContracts.resolveStringImports(
                    in: "import \"FlowCron\"",
                    for: .emulator,
                    overrides: ["FlowCron": address]
                )
            }
        }
    }

    @Test("Overrides take precedence over the built-in table")
    func precedence() throws {
        let out = try FlowSystemContracts.resolveStringImports(
            in: "import \"FlowCron\"",
            for: .testnet,
            overrides: ["FlowCron": "0x0000000000000001"]
        )
        #expect(out == "import FlowCron from 0x0000000000000001")
    }

    @Test("Empty overrides match the original behaviour")
    func unchanged() throws {
        let src = "import \"FlowCron\"\nimport \"FlowToken\"\n"
        for chain in [Flow.ChainID.testnet, .mainnet] {
            let a = try FlowSystemContracts.resolveStringImports(in: src, for: chain)
            let b = try FlowSystemContracts.resolveStringImports(in: src, for: chain, overrides: [:])
            #expect(a == b)
        }
    }
}
