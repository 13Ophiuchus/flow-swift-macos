//
//  FlowCronOperation.swift
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//    http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
//  Added by Nicholas Reich on 2026-12-30.
//

import BigInt
import Foundation

public extension FlowSchedulePriority {
    /// Raw value expected by FlowCron's `ScheduleCronHandler` (0 = High, 1 = Medium, 2 = Low).
    var cronRawValue: UInt8 {
        switch self {
        case .high: return 0
        case .medium: return 1
        case .low: return 2
        }
    }
}

/// Transactions that manage FlowCron handlers (onflow/flow-cron).
/// Cadence mirrors the upstream `CreateCronHandler`, `ScheduleCronHandler`
/// and `CancelCronSchedule` transactions; imports are name-based and resolved
/// per network by `FlowSystemContracts`. FlowCron is deployed on testnet and
/// mainnet only.
public enum FlowCronOperation: Sendable, Equatable {
    /// Wraps an existing handler at `wrappedHandlerPath` in a cron handler saved at `cronHandlerPath`.
    /// Paths are storage identifiers, e.g. `"MyCronHandler"`.
    case createHandler(
        expression: FlowCronExpression,
        wrappedHandlerPath: String,
        cronHandlerPath: String
    )
    /// Bootstraps the executor + keeper chain for the first cron tick and pays both fees.
    /// `executorEffort` is 100-9999; `keeperEffort` 2500 is recommended upstream.
    case schedule(
        cronHandlerPath: String,
        wrappedData: Flow.Cadence.FValue?,
        priority: FlowSchedulePriority,
        executorEffort: UInt64,
        keeperEffort: UInt64
    )
    /// Cancels the pending executor and keeper transactions and refunds fees.
    case cancel(cronHandlerPath: String)

    private static func storagePath(_ identifier: String) -> Flow.Argument {
        Flow.Argument(value: .path(Flow.Argument.Path(domain: "storage", identifier: identifier)))
    }

    public var cadence: String {
        switch self {
        case .createHandler:
            return """
            import "FlowCron"
            import "FlowTransactionSchedulerUtils"
            import "FlowTransactionScheduler"
            import "FlowToken"
            import "FungibleToken"

            transaction(
                cronExpression: String,
                wrappedHandlerStoragePath: StoragePath,
                cronHandlerStoragePath: StoragePath
            ) {
                prepare(acct: auth(BorrowValue, IssueStorageCapabilityController, SaveValue) &Account) {
                    if acct.storage.borrow<&{FlowTransactionSchedulerUtils.Manager}>(from: FlowTransactionSchedulerUtils.managerStoragePath) == nil {
                        acct.storage.save(<-FlowTransactionSchedulerUtils.createManager(), to: FlowTransactionSchedulerUtils.managerStoragePath)
                    }

                    let wrappedHandlerCap = acct.capabilities.storage.issue<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}>(
                        wrappedHandlerStoragePath
                    )

                    let feeProviderCap = acct.capabilities.storage.issue<auth(FungibleToken.Withdraw) &FlowToken.Vault>(
                        /storage/flowTokenVault
                    )

                    let schedulerManagerCap = acct.capabilities.storage.issue<auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}>(
                        FlowTransactionSchedulerUtils.managerStoragePath
                    )

                    let cronHandler <- FlowCron.createCronHandler(
                        cronExpression: cronExpression,
                        wrappedHandlerCap: wrappedHandlerCap,
                        feeProviderCap: feeProviderCap,
                        schedulerManagerCap: schedulerManagerCap
                    )
                    acct.storage.save(<-cronHandler, to: cronHandlerStoragePath)
                }
            }
            """
        case .schedule:
            return """
            import "FlowCron"
            import "FlowTransactionSchedulerUtils"
            import "FlowTransactionScheduler"
            import "FlowToken"
            import "FungibleToken"
            import "FlowCronUtils"

            transaction(
                cronHandlerStoragePath: StoragePath,
                wrappedData: AnyStruct?,
                executorPriority: UInt8,
                executorExecutionEffort: UInt64,
                keeperExecutionEffort: UInt64
            ) {
                let manager: auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}
                let executorTime: UInt64
                let keeperTime: UInt64
                let cronHandlerCap: Capability<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}>
                let executorContext: FlowCron.CronContext
                let keeperContext: FlowCron.CronContext
                let executorFees: @FlowToken.Vault
                let keeperFees: @FlowToken.Vault

                prepare(signer: auth(BorrowValue, IssueStorageCapabilityController, SaveValue) &Account) {
                    if signer.storage.borrow<&{FlowTransactionSchedulerUtils.Manager}>(from: FlowTransactionSchedulerUtils.managerStoragePath) == nil {
                        signer.storage.save(<-FlowTransactionSchedulerUtils.createManager(), to: FlowTransactionSchedulerUtils.managerStoragePath)
                    }

                    self.manager = signer.storage.borrow<auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}>(
                        from: FlowTransactionSchedulerUtils.managerStoragePath
                    ) ?? panic("Cannot borrow manager")

                    let cronHandler = signer.storage.borrow<&FlowCron.CronHandler>(from: cronHandlerStoragePath)
                        ?? panic("CronHandler not found at specified path")

                    let cronSpec = cronHandler.getCronSpec()

                    let currentTime = UInt64(getCurrentBlock().timestamp)
                    self.executorTime = FlowCronUtils.nextTick(spec: cronSpec, afterUnix: currentTime)
                        ?? panic("Cannot find next execution time for cron expression")
                    self.keeperTime = self.executorTime + FlowCron.keeperOffset

                    self.cronHandlerCap = signer.capabilities.storage.issue<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}>(
                        cronHandlerStoragePath
                    )

                    self.executorContext = FlowCron.CronContext(
                        executionMode: FlowCron.ExecutionMode.Executor,
                        executorPriority: FlowTransactionScheduler.Priority(rawValue: executorPriority)!,
                        executorExecutionEffort: executorExecutionEffort,
                        keeperExecutionEffort: keeperExecutionEffort,
                        wrappedData: wrappedData
                    )

                    self.keeperContext = FlowCron.CronContext(
                        executionMode: FlowCron.ExecutionMode.Keeper,
                        executorPriority: FlowTransactionScheduler.Priority(rawValue: executorPriority)!,
                        executorExecutionEffort: executorExecutionEffort,
                        keeperExecutionEffort: keeperExecutionEffort,
                        wrappedData: wrappedData
                    )

                    let executorEstimate = FlowTransactionScheduler.estimate(
                        data: self.executorContext,
                        timestamp: UFix64(self.executorTime),
                        priority: FlowTransactionScheduler.Priority(rawValue: executorPriority)!,
                        executionEffort: executorExecutionEffort
                    )

                    let executorFee = executorEstimate.flowFee ?? panic("Cannot estimate executor fee")

                    let keeperEstimate = FlowTransactionScheduler.estimate(
                        data: self.keeperContext,
                        timestamp: UFix64(self.keeperTime),
                        priority: FlowCron.keeperPriority,
                        executionEffort: keeperExecutionEffort
                    )

                    let keeperFee = keeperEstimate.flowFee ?? panic("Cannot estimate keeper fee")

                    let totalFee = executorFee + keeperFee

                    let feeVault = signer.storage.borrow<auth(FungibleToken.Withdraw) &FlowToken.Vault>(from: /storage/flowTokenVault)
                        ?? panic("Flow token vault not found")

                    if feeVault.balance < totalFee {
                        panic("Insufficient funds: required ".concat(totalFee.toString()).concat(" FLOW (executor: ").concat(executorFee.toString()).concat(", keeper: ").concat(keeperFee.toString()).concat("), available ").concat(feeVault.balance.toString()))
                    }

                    self.executorFees <- feeVault.withdraw(amount: executorFee) as! @FlowToken.Vault
                    self.keeperFees <- feeVault.withdraw(amount: keeperFee) as! @FlowToken.Vault
                }

                execute {
                    let executorTxID = self.manager.schedule(
                        handlerCap: self.cronHandlerCap,
                        data: self.executorContext,
                        timestamp: UFix64(self.executorTime),
                        priority: FlowTransactionScheduler.Priority(rawValue: executorPriority)!,
                        executionEffort: executorExecutionEffort,
                        fees: <-self.executorFees
                    )

                    let keeperTxID = self.manager.schedule(
                        handlerCap: self.cronHandlerCap,
                        data: self.keeperContext,
                        timestamp: UFix64(self.keeperTime),
                        priority: FlowCron.keeperPriority,
                        executionEffort: keeperExecutionEffort,
                        fees: <-self.keeperFees
                    )
                }
            }
            """
        case .cancel:
            return """
            import "FlowCron"
            import "FlowTransactionSchedulerUtils"
            import "FlowTransactionScheduler"
            import "FlowToken"
            import "FungibleToken"

            transaction(cronHandlerStoragePath: StoragePath) {
                let manager: auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}
                let feeReceiver: &{FungibleToken.Receiver}
                let executorID: UInt64?
                let keeperID: UInt64?

                prepare(signer: auth(BorrowValue, IssueStorageCapabilityController, SaveValue) &Account) {
                    if signer.storage.borrow<&{FlowTransactionSchedulerUtils.Manager}>(from: FlowTransactionSchedulerUtils.managerStoragePath) == nil {
                        signer.storage.save(<-FlowTransactionSchedulerUtils.createManager(), to: FlowTransactionSchedulerUtils.managerStoragePath)
                    }

                    self.manager = signer.storage.borrow<auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}>(
                        from: FlowTransactionSchedulerUtils.managerStoragePath
                    ) ?? panic("Cannot borrow manager")

                    self.feeReceiver = signer.storage.borrow<&{FungibleToken.Receiver}>(from: /storage/flowTokenVault)
                        ?? panic("Could not borrow FlowToken receiver")

                    let cronHandler = signer.storage.borrow<&FlowCron.CronHandler>(from: cronHandlerStoragePath)
                        ?? panic("CronHandler not found at specified path")

                    self.executorID = cronHandler.getNextScheduledExecutorID()
                    self.keeperID = cronHandler.getNextScheduledKeeperID()
                }

                execute {
                    var cancelledCount = 0

                    if let id = self.executorID {
                        if let txData = FlowTransactionScheduler.getTransactionData(id: id) {
                            if txData.status == FlowTransactionScheduler.Status.Scheduled {
                                let refund <- self.manager.cancel(id: id)
                                self.feeReceiver.deposit(from: <-refund)
                                cancelledCount = cancelledCount + 1
                            }
                        }
                    }

                    if let id = self.keeperID {
                        if let txData = FlowTransactionScheduler.getTransactionData(id: id) {
                            if txData.status == FlowTransactionScheduler.Status.Scheduled {
                                let refund <- self.manager.cancel(id: id)
                                self.feeReceiver.deposit(from: <-refund)
                                cancelledCount = cancelledCount + 1
                            }
                        }
                    }

                    log("Cancelled ".concat(cancelledCount.toString()).concat(" transaction(s)"))
                }
            }
            """
        }
    }

    public var arguments: [Flow.Argument] {
        switch self {
        case let .createHandler(expression, wrappedHandlerPath, cronHandlerPath):
            return [
                Flow.Argument(value: .string(expression.value)),
                Self.storagePath(wrappedHandlerPath),
                Self.storagePath(cronHandlerPath),
            ]
        case let .schedule(cronHandlerPath, wrappedData, priority, executorEffort, keeperEffort):
            return [
                Self.storagePath(cronHandlerPath),
                Flow.Argument(value: .optional(wrappedData)),
                Flow.Argument(value: .uint8(priority.cronRawValue)),
                Flow.Argument(value: .uint64(executorEffort)),
                Flow.Argument(value: .uint64(keeperEffort)),
            ]
        case let .cancel(cronHandlerPath):
            return [Self.storagePath(cronHandlerPath)]
        }
    }
}

@FlowActor
public extension Flow {
    /// Builds an unsigned FlowCron management transaction (testnet and mainnet only).
    func buildCronOperation(
        _ operation: FlowCronOperation,
        chainID: Flow.ChainID? = nil,
        payer: Flow.Address,
        proposerKey: Flow.TransactionProposalKey,
        limit: UInt64 = 9999
    ) async throws -> Flow.Transaction {
        try await buildCronOperation(
            operation,
            chainID: chainID,
            payer: payer,
            proposerKey: proposerKey,
            limit: limit,
            contractOverrides: [:]
        )
    }

    /// Builds an unsigned FlowCron management transaction with explicit contract
    /// addresses, e.g. `["FlowCron": addr, "FlowCronUtils": addr]` for a local
    /// emulator where flow-cron was deployed with `flow project deploy`.
    func buildCronOperation(
        _ operation: FlowCronOperation,
        chainID: Flow.ChainID? = nil,
        payer: Flow.Address,
        proposerKey: Flow.TransactionProposalKey,
        limit: UInt64 = 9999,
        contractOverrides: [String: String]
    ) async throws -> Flow.Transaction {
        let resolvedChainID: Flow.ChainID
        if let chainID {
            resolvedChainID = chainID
        } else {
            resolvedChainID = await FlowActors.config.chainID
        }
        let script = try FlowSystemContracts.resolveStringImports(
            in: operation.cadence,
            for: resolvedChainID,
            overrides: contractOverrides
        )
        return try await buildTransaction(
            chainID: resolvedChainID,
            script: script,
            agrument: operation.arguments,
            authorizer: [payer],
            payerAddress: payer,
            proposerKey: proposerKey,
            limit: BigUInt(limit)
        )
    }
}
