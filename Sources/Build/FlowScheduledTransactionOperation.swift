//
//  FlowScheduledTransactionOperation.swift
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

import Foundation

/// Scheduler priority. Mapped to `FlowTransactionScheduler.Priority` by name inside Cadence.
public enum FlowSchedulePriority: String, Sendable, CaseIterable {
    case high
    case medium
    case low
}

/// A script and its arguments, ready for `executeScriptAtLatestBlock`.
public struct FlowScriptTemplate: Sendable, Equatable {
    public let cadence: String
    public let arguments: [Flow.Argument]

    public init(cadence: String, arguments: [Flow.Argument]) {
        self.cadence = cadence
        self.arguments = arguments
    }
}

/// Scheduled-transaction management via `FlowTransactionSchedulerUtils.Manager`.
/// Imports use the name-based form (`import "Contract"`), resolved per network at build time.
public enum FlowScheduledTransactionOperation: Sendable, Equatable {
    /// Creates and publishes the manager only if the account has none (idempotent).
    case setupManager

    /// `handlerStoragePath`: identifier of the storage path holding the handler resource
    /// (for example `"myHandler"` for `/storage/myHandler`).
    case schedule(
        handlerStoragePath: String,
        timestamp: Decimal,
        priority: FlowSchedulePriority,
        executionEffort: UInt64,
        feeAmount: Decimal,
        data: Flow.Cadence.FValue?
    )

    case cancel(id: UInt64)

    public var cadence: String {
        switch self {
        case .setupManager:
            return """
            import "FlowTransactionSchedulerUtils"

            transaction {
                prepare(account: auth(BorrowValue, SaveValue, IssueStorageCapabilityController, PublishCapability) &Account) {
                    if !account.storage.check<@{FlowTransactionSchedulerUtils.Manager}>(
                        from: FlowTransactionSchedulerUtils.managerStoragePath
                    ) {
                        let manager <- FlowTransactionSchedulerUtils.createManager()
                        account.storage.save(<-manager, to: FlowTransactionSchedulerUtils.managerStoragePath)

                        let managerRef = account.capabilities.storage.issue<&{FlowTransactionSchedulerUtils.Manager}>(
                            FlowTransactionSchedulerUtils.managerStoragePath
                        )
                        account.capabilities.publish(managerRef, at: FlowTransactionSchedulerUtils.managerPublicPath)
                    }
                }
            }
            """
        case .schedule:
            return """
            import "FlowTransactionScheduler"
            import "FlowTransactionSchedulerUtils"
            import "FlowToken"
            import "FungibleToken"

            transaction(
                handlerStoragePath: StoragePath,
                timestamp: UFix64,
                priority: String,
                executionEffort: UInt64,
                feeAmount: UFix64,
                data: AnyStruct?
            ) {
                prepare(account: auth(BorrowValue, IssueStorageCapabilityController, GetStorageCapabilityController) &Account) {
                    var handlerCap: Capability<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}>? = nil

                    for controller in account.capabilities.storage.getControllers(forPath: handlerStoragePath) {
                        if let cap = controller.capability as? Capability<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}> {
                            handlerCap = cap
                            break
                        }
                    }
                    if handlerCap == nil {
                        handlerCap = account.capabilities.storage.issue<auth(FlowTransactionScheduler.Execute) &{FlowTransactionScheduler.TransactionHandler}>(handlerStoragePath)
                    }

                    let vault = account.storage.borrow<auth(FungibleToken.Withdraw) &FlowToken.Vault>(from: /storage/flowTokenVault)
                        ?? panic("Could not borrow FlowToken vault")
                    let fees <- vault.withdraw(amount: feeAmount) as! @FlowToken.Vault

                    let priorityEnum: FlowTransactionScheduler.Priority = priority == "high"
                        ? FlowTransactionScheduler.Priority.High
                        : (priority == "medium" ? FlowTransactionScheduler.Priority.Medium : FlowTransactionScheduler.Priority.Low)

                    let manager = account.storage.borrow<auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}>(
                        from: FlowTransactionSchedulerUtils.managerStoragePath
                    ) ?? panic("Could not borrow a Manager reference; run the manager setup transaction first")

                    manager.schedule(
                        handlerCap: handlerCap!,
                        data: data,
                        timestamp: timestamp,
                        priority: priorityEnum,
                        executionEffort: executionEffort,
                        fees: <-fees
                    )
                }
            }
            """
        case .cancel:
            return """
            import "FlowTransactionSchedulerUtils"
            import "FlowToken"
            import "FungibleToken"

            transaction(id: UInt64) {
                prepare(account: auth(BorrowValue) &Account) {
                    let manager = account.storage.borrow<auth(FlowTransactionSchedulerUtils.Owner) &{FlowTransactionSchedulerUtils.Manager}>(
                        from: FlowTransactionSchedulerUtils.managerStoragePath
                    ) ?? panic("Could not borrow a Manager reference")
                    let vault = account.storage.borrow<&FlowToken.Vault>(from: /storage/flowTokenVault)
                        ?? panic("Could not borrow FlowToken vault")

                    vault.deposit(from: <-manager.cancel(id: id))
                }
            }
            """
        }
    }

    public var arguments: [Flow.Argument] {
        switch self {
        case .setupManager:
            return []
        case let .schedule(path, timestamp, priority, effort, fee, data):
            return [
                Flow.Argument(value: .path(Flow.Argument.Path(domain: "storage", identifier: path))),
                Flow.Argument(value: .ufix64(timestamp)),
                Flow.Argument(value: .string(priority.rawValue)),
                Flow.Argument(value: .uint64(effort)),
                Flow.Argument(value: .ufix64(fee)),
                Flow.Argument(value: .optional(data)),
            ]
        case let .cancel(id):
            return [Flow.Argument(value: .uint64(id))]
        }
    }
}

public extension FlowScriptTemplate {
    /// Read-only fee estimate through `FlowTransactionScheduler.estimate`.
    static func estimateScheduledTransactionFees(
        timestamp: Decimal,
        priority: FlowSchedulePriority,
        executionEffort: UInt64,
        data: Flow.Cadence.FValue? = nil
    ) -> FlowScriptTemplate {
        FlowScriptTemplate(
            cadence: """
            import "FlowTransactionScheduler"

            access(all) fun main(
                data: AnyStruct?,
                timestamp: UFix64,
                priority: String,
                executionEffort: UInt64
            ): FlowTransactionScheduler.EstimatedScheduledTransaction {
                let priorityEnum: FlowTransactionScheduler.Priority = priority == "high"
                    ? FlowTransactionScheduler.Priority.High
                    : (priority == "medium" ? FlowTransactionScheduler.Priority.Medium : FlowTransactionScheduler.Priority.Low)

                return FlowTransactionScheduler.estimate(
                    data: data,
                    timestamp: timestamp,
                    priority: priorityEnum,
                    executionEffort: executionEffort
                )
            }
            """,
            arguments: [
                Flow.Argument(value: .optional(data)),
                Flow.Argument(value: .ufix64(timestamp)),
                Flow.Argument(value: .string(priority.rawValue)),
                Flow.Argument(value: .uint64(executionEffort)),
            ]
        )
    }
}
