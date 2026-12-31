//
//  ContractAddress.swift
//  Flow
//
//  Created by Hao Fu on 1/4/2025.
//  Reviewed for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-19.
//

import Foundation

/// Contract Address Register manages the mapping of contract names to their addresses
/// for different Flow networks (mainnet, testnet).
public final class ContractAddressRegister {
    /// Contract addresses for each network.
    private var addresses: [Flow.ChainID: [String: String]]

    public init() {
        addresses = [:]
    }

    public func setAddress(
        _ address: String,
        for name: String,
        on chainID: Flow.ChainID
    ) {
        var map = addresses[chainID] ?? [:]
        map[name] = address
        addresses[chainID] = map
    }

    public func address(for name: String, on chainID: Flow.ChainID) -> String? {
        addresses[chainID]?[name]
    }

    /// Resolve `import X from 0x...` in a script, based on configured addresses.
    public func resolveImports(in script: String, for chainID: Flow.ChainID) -> String {
        guard let map = addresses[chainID], !map.isEmpty else {
            return script
        }

        var result = script
        for (name, address) in map {
            let normalized = address.hasPrefix("0x") ? address : "0x" + address
            let pattern = "(import\\s+\(NSRegularExpression.escapedPattern(for: name))\\s+from\\s+)\\S+"
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(result.startIndex..., in: result)
            result = regex.stringByReplacingMatches(
                in: result,
                options: [],
                range: range,
                withTemplate: "$1" + NSRegularExpression.escapedTemplate(for: normalized)
            )
        }
        return result
    }
}

/// Actor wrapper so import resolution can be used safely across tasks.
public actor ContractAddressRegisterActor {
    public static let shared = ContractAddressRegisterActor()

    private let storage = ContractAddressRegister()

    public init() {}

    public func setAddress(
        _ address: String,
        for name: String,
        on chainID: Flow.ChainID
    ) {
        storage.setAddress(address, for: name, on: chainID)
    }

    public func address(for name: String, on chainID: Flow.ChainID) -> String? {
        storage.address(for: name, on: chainID)
    }

    public func resolveImports(in script: String, for chainID: Flow.ChainID) -> String {
        storage.resolveImports(in: script, for: chainID)
    }

    public func loadContractMap(fromPath path: String) throws {
        try FlowAddressLoader.loadContractMap(fromPath: path, into: storage)
    }
}
