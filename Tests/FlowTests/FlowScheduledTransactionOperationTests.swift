//
//  FlowScheduledTransactionOperationTests.swift
//
//  Added by Nicholas Reich on 2026-12-30.
//

@testable import Flow
import Foundation
import Testing

@Suite("FlowScheduledTransactionOperation")
struct FlowScheduledTransactionOperationTests {
    @Test func setupManagerIsIdempotentAndArgumentFree() {
        let op = FlowScheduledTransactionOperation.setupManager
        #expect(op.cadence.contains("if !account.storage.check<@{FlowTransactionSchedulerUtils.Manager}>"))
        #expect(op.cadence.contains("createManager()"))
        #expect(op.arguments.isEmpty)
    }

    @Test func scheduleArguments() {
        let op = FlowScheduledTransactionOperation.schedule(
            handlerStoragePath: "myHandler",
            timestamp: Decimal(1_800_000_000),
            priority: .medium,
            executionEffort: 500,
            feeAmount: Decimal(string: "0.5")!,
            data: .string("hello")
        )
        let args = op.arguments
        #expect(args.count == 6)

        if case let .path(path) = args[0].value {
            #expect(path.domain == "storage")
            #expect(path.identifier == "myHandler")
        } else {
            Issue.record("first argument must be a storage path")
        }
        #expect(args[1].value.toUFix64() == Decimal(1_800_000_000))
        #expect(args[2].value.toString() == "medium")
        #expect(args[3].value.toUInt64() == 500)
        #expect(args[4].value.toUFix64() == Decimal(string: "0.5"))
        #expect(args[5].value.toOptional()?.toString() == "hello")
    }

    @Test func scheduleWithoutDataEncodesNilOptional() {
        let op = FlowScheduledTransactionOperation.schedule(
            handlerStoragePath: "h",
            timestamp: 1,
            priority: .high,
            executionEffort: 1,
            feeAmount: 1,
            data: nil
        )
        #expect(op.arguments[5].value.toOptional() == nil)
        #expect(op.arguments[5].value == .optional(nil))
    }

    @Test func scheduleTemplateCoversAllPrioritiesAndEntitlements() {
        let cadence = FlowScheduledTransactionOperation.schedule(
            handlerStoragePath: "h", timestamp: 1, priority: .low,
            executionEffort: 1, feeAmount: 1, data: nil
        ).cadence
        for name in ["High", "Medium", "Low"] {
            #expect(cadence.contains("FlowTransactionScheduler.Priority.\(name)"))
        }
        #expect(cadence.contains("IssueStorageCapabilityController"))
        #expect(!cadence.contains("auth(Storage"))
        #expect(!cadence.contains("SaveValue"))
    }

    @Test func cancelUsesBorrowOnly() {
        let op = FlowScheduledTransactionOperation.cancel(id: 42)
        #expect(op.cadence.contains("auth(BorrowValue) &Account"))
        #expect(op.cadence.contains("manager.cancel(id: id)"))
        #expect(op.arguments.count == 1)
        #expect(op.arguments[0].value.toUInt64() == 42)
    }

    @Test func estimateScriptTemplate() {
        let script = FlowScriptTemplate.estimateScheduledTransactionFees(
            timestamp: Decimal(1_800_000_000), priority: .high, executionEffort: 100
        )
        #expect(script.cadence.contains("FlowTransactionScheduler.estimate("))
        #expect(script.arguments.count == 4)
        #expect(script.arguments[2].value.toString() == "high")
        #expect(script.arguments[3].value.toUInt64() == 100)
    }
}
