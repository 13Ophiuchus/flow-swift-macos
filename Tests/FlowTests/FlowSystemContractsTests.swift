//
//  FlowSystemContractsTests.swift
//
//  Added by Nicholas Reich on 2026-12-30.
//

@testable import Flow
import Foundation
import Testing

@Suite("FlowSystemContracts")
struct FlowSystemContractsTests {
    @Test func resolvesKnownImports() throws {
        let out = try FlowSystemContracts.resolveStringImports(
            in: "import \"FlowToken\"\nimport \"FungibleToken\"",
            for: .mainnet
        )
        #expect(out.contains("import FlowToken from 0x1654653399040a61"))
        #expect(out.contains("import FungibleToken from 0xf233dcee88fe0abe"))
        #expect(!out.contains("import \""))
    }

    @Test func schedulerTemplatesResolveOnEveryChain() throws {
        let operations: [FlowScheduledTransactionOperation] = [
            .setupManager,
            .cancel(id: 1),
            .schedule(
                handlerStoragePath: "h", timestamp: 1, priority: .high,
                executionEffort: 1, feeAmount: 1, data: nil
            ),
        ]
        for chain in [Flow.ChainID.mainnet, .testnet, .emulator] {
            for op in operations {
                let out = try FlowSystemContracts.resolveStringImports(in: op.cadence, for: chain)
                #expect(!out.contains("import \""))
                #expect(out.contains("from 0x"))
            }
        }
    }

    @Test func testnetSchedulerAddress() throws {
        let out = try FlowSystemContracts.resolveStringImports(
            in: "import \"FlowTransactionScheduler\"",
            for: .testnet
        )
        #expect(out == "import FlowTransactionScheduler from 0x8c5303eaa26202d6")
        #expect(FlowSystemContracts.address(of: "FlowToken", on: .emulator) == "0x0ae53cb6e3f42a79")
    }

    @Test func unknownContractThrows() {
        #expect(throws: (any Error).self) {
            _ = try FlowSystemContracts.resolveStringImports(in: "import \"Nope\"", for: .mainnet)
        }
    }

    @Test func unsupportedChainThrowsOnlyWhenImportsRemain() throws {
        #expect(throws: (any Error).self) {
            _ = try FlowSystemContracts.resolveStringImports(in: "import \"FlowToken\"", for: .unknown)
        }
        let plain = try FlowSystemContracts.resolveStringImports(in: "access(all) fun main() {}", for: .unknown)
        #expect(plain == "access(all) fun main() {}")
    }
}
