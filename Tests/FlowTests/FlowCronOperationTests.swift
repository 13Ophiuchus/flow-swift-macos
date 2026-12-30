//
//  FlowCronOperationTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

@Suite("FlowCronOperation")
struct FlowCronOperationTests {
    private let expression = try! FlowCronExpression("0 0 * * *")

    private var operations: [FlowCronOperation] {
        [
            .createHandler(expression: expression, wrappedHandlerPath: "Wrapped", cronHandlerPath: "Cron"),
            .schedule(cronHandlerPath: "Cron", wrappedData: nil, priority: .low, executorEffort: 500, keeperEffort: 2500),
            .cancel(cronHandlerPath: "Cron"),
        ]
    }

    @Test("Every template resolves on testnet and mainnet")
    func resolvesEverywhere() throws {
        for op in operations {
            for chain in [Flow.ChainID.testnet, .mainnet] {
                let script = try FlowSystemContracts.resolveStringImports(in: op.cadence, for: chain)
                #expect(!script.contains("import \""))
                #expect(script.contains("import FlowCron from"))
            }
        }
    }

    @Test("Templates fail on emulator")
    func emulatorFails() {
        for op in operations {
            #expect(throws: (any Error).self) {
                try FlowSystemContracts.resolveStringImports(in: op.cadence, for: .emulator)
            }
        }
    }

    @Test("Priority raw values match FlowCron")
    func priorities() {
        #expect(FlowSchedulePriority.high.cronRawValue == 0)
        #expect(FlowSchedulePriority.medium.cronRawValue == 1)
        #expect(FlowSchedulePriority.low.cronRawValue == 2)
    }

    @Test("Argument counts and order")
    func arguments() {
        let ops = operations
        #expect(ops[0].arguments.count == 3)
        #expect(ops[1].arguments.count == 5)
        #expect(ops[2].arguments.count == 1)
        #expect(ops[0].arguments[0] == Flow.Argument(value: .string("0 0 * * *")))
        #expect(ops[1].arguments[2] == Flow.Argument(value: .uint8(2)))
        #expect(ops[1].arguments[4] == Flow.Argument(value: .uint64(2500)))
    }
}
