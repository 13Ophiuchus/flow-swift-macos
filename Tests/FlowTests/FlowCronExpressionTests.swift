//
//  FlowCronExpressionTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

@Suite("FlowCronExpression")
struct FlowCronExpressionTests {
    @Test("Accepts documented patterns", arguments: [
        "* * * * *", "*/5 * * * *", "0 * * * *", "0 0 * * *", "0 12 * * *",
        "0 0 * * 0", "0 0 1 * *", "0 9-17 * * 1-5", "*/15 9-17 * * 1-5",
        "0 0,12 * * *", "10-30/5 * * * *",
    ])
    func valid(expression: String) throws {
        #expect(try FlowCronExpression(expression).value == expression)
    }

    @Test("Normalizes whitespace")
    func normalizes() throws {
        #expect(try FlowCronExpression("  0   0  * *   * ").value == "0 0 * * *")
    }

    @Test("Rejects malformed expressions", arguments: [
        "", "* * * *", "* * * * * *", "60 * * * *", "* 24 * * *", "* * 0 * *",
        "* * * 13 *", "* * * * 7", "5-1 * * * *", "*/0 * * * *", "a * * * *",
        "1,,2 * * * *", "1-2-3 * * * *", "*/2/3 * * * *",
    ])
    func invalid(expression: String) {
        #expect(throws: (any Error).self) { try FlowCronExpression(expression) }
    }
}

@Suite("FlowSystemContracts cron imports")
struct FlowCronImportTests {
    @Test("Resolves FlowCron imports on testnet and mainnet")
    func resolves() throws {
        let src = "import \"FlowCron\"\nimport \"FlowCronUtils\"\n"
        let test = try FlowSystemContracts.resolveStringImports(in: src, for: .testnet)
        #expect(test.contains("import FlowCron from 0x5cbfdec870ee216d"))
        #expect(test.contains("import FlowCronUtils from 0x5cbfdec870ee216d"))
        let main = try FlowSystemContracts.resolveStringImports(in: src, for: .mainnet)
        #expect(main.contains("import FlowCron from 0x6dec6e64a13b881e"))
    }

    @Test("Throws on emulator, where FlowCron is not deployed")
    func emulatorThrows() {
        #expect(throws: (any Error).self) {
            try FlowSystemContracts.resolveStringImports(in: "import \"FlowCron\"", for: .emulator)
        }
    }
}
