//
//  FlowSystemContracts.swift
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

/// Addresses of system and scheduler contracts, used to rewrite name-style
/// imports (`import "FlowToken"`) into address imports a Flow node accepts.
public enum FlowSystemContracts {
    private static func table(for chainID: Flow.ChainID) -> [String: String]? {
        switch chainID {
        case .mainnet:
            return [
                "FungibleToken": "0xf233dcee88fe0abe",
                "FlowToken": "0x1654653399040a61",
                "FlowTransactionScheduler": "0xe467b9dd11fa00df",
                "FlowTransactionSchedulerUtils": "0xe467b9dd11fa00df",
                "FlowCron": "0x6dec6e64a13b881e",
                "FlowCronUtils": "0x6dec6e64a13b881e",
            ]
        case .testnet:
            return [
                "FungibleToken": "0x9a0766d93b6608b7",
                "FlowToken": "0x7e60df042a9c0868",
                "FlowTransactionScheduler": "0x8c5303eaa26202d6",
                "FlowTransactionSchedulerUtils": "0x8c5303eaa26202d6",
                "FlowCron": "0x5cbfdec870ee216d",
                "FlowCronUtils": "0x5cbfdec870ee216d",
            ]
        case .emulator:
            return [
                "FungibleToken": "0xee82856bf20e2aa6",
                "FlowToken": "0x0ae53cb6e3f42a79",
                "FlowTransactionScheduler": "0xf8d6e0586b0a20c7",
                "FlowTransactionSchedulerUtils": "0xf8d6e0586b0a20c7",
            ]
        default:
            return nil
        }
    }

    private static func normalizedAddress(_ raw: String) throws -> String {
        let hex = raw.hasPrefix("0x") ? String(raw.dropFirst(2)) : raw
        guard !hex.isEmpty, hex.count <= 16, hex.allSatisfy(\.isHexDigit) else {
            throw Flow.FError.customError(msg: "Invalid contract address override: \(raw)")
        }
        return "0x" + hex.lowercased()
    }

    /// Address (with `0x` prefix) of a known contract on a supported chain.
    public static func address(of contract: String, on chainID: Flow.ChainID) -> String? {
        table(for: chainID)?[contract]
    }

    /// Rewrites `import "Name"` into `import Name from 0x…`.
    /// Throws if any name-style import remains unresolved.
    public static func resolveStringImports(
        in cadence: String,
        for chainID: Flow.ChainID
    ) throws -> String {
        try resolveStringImports(in: cadence, for: chainID, overrides: [:])
    }

    /// Same as above, but `overrides` (contract name to address) take precedence
    /// over the built-in table. Use this for contracts without a fixed address,
    /// such as FlowCron on a local emulator.
    public static func resolveStringImports(
        in cadence: String,
        for chainID: Flow.ChainID,
        overrides: [String: String]
    ) throws -> String {
        var result = cadence
        var merged = table(for: chainID) ?? [:]
        for (name, raw) in overrides {
            merged[name] = try normalizedAddress(raw)
        }
        for (name, address) in merged {
            result = result.replacingOccurrences(
                of: "import \"\(name)\"",
                with: "import \(name) from \(address)"
            )
        }
        if result.contains("import \"") {
            throw Flow.FError.customError(
                msg: "Unresolved name-style import for chain \(chainID.name)"
            )
        }
        return result
    }
}

@FlowActor
public extension Flow {
    /// Builds an unsigned scheduled-transaction management transaction.
    /// Sign with your `FlowSigner`s and send as usual.
    func buildScheduledOperation(
        _ operation: FlowScheduledTransactionOperation,
        chainID: Flow.ChainID? = nil,
        payer: Flow.Address,
        proposerKey: Flow.TransactionProposalKey,
        limit: UInt64 = 9999
    ) async throws -> Flow.Transaction {
        let resolvedChainID: Flow.ChainID
        if let chainID {
            resolvedChainID = chainID
        } else {
            resolvedChainID = await FlowActors.config.chainID
        }
        let script = try FlowSystemContracts.resolveStringImports(
            in: operation.cadence,
            for: resolvedChainID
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
