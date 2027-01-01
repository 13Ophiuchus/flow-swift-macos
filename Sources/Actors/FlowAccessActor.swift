//
//  FlowAccessActor.swift
//  Flow
//
//  Edited for Swift 6 concurrency & actors by Nicholas Reich.
//

import Foundation

/// An actor that serializes access to the Flow Access API.
///
/// It wraps a `FlowAccessProtocol` client (HTTP by default) and can be reconfigured for another chain
/// or replaced with a custom client, for example in tests.
public actor FlowAccessActor {
    /// The shared instance, using the mainnet HTTP client until `configure(chainID:accessAPI:syncConfig:)` is called.
    public static let shared = FlowAccessActor()

    private var client: any FlowAccessProtocol

    /// Creates an actor backed by an HTTP client for the given chain.
    /// - Parameter initialChainID: The chain to connect to. Defaults to `.mainnet`.
    public init(initialChainID: Flow.ChainID = .mainnet) {
        client = FlowHTTPAPI(chainID: initialChainID)
    }

    /// Configure this actor's underlying API client.
    ///
    /// Pass `syncConfig: true` (the default for the global singleton via
    /// `Flow.shared.configure`) to also update `FlowActors.config` so that
    /// `Flow.chainID` reflects the new chain. Pass `syncConfig: false` when
    /// configuring a **suite-local** actor in tests to avoid mutating global
    /// state from concurrent test suites.
    public func configure(
        chainID: Flow.ChainID,
        accessAPI: (any FlowAccessProtocol)? = nil,
        syncConfig: Bool = false
    ) async {
        if let accessAPI {
            client = accessAPI
        } else {
            client = FlowHTTPAPI(chainID: chainID)
        }
        if syncConfig {
            // Keep FlowConfigActor's chainID in sync for production callers.
            // Test code must pass syncConfig: false (the default) so that
            // suite-local actors do not race against FlowActors.config.
            await FlowActors.config.updateChainID(chainID)
        }
    }

    /// The access client currently used for all requests.
    public var currentClient: any FlowAccessProtocol {
        client
    }

    /// Checks that the access node is reachable.
    /// - Returns: `true` when the node responds.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func ping() async throws -> Bool {
        try await client.ping()
    }

    /// Fetches the header of the latest block.
    /// - Parameter blockStatus: Whether to use the latest finalized or sealed block. Defaults to `.final`.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getLatestBlockHeader(
        blockStatus: Flow.BlockStatus = .final
    ) async throws -> Flow.BlockHeader {
        try await client.getLatestBlockHeader(blockStatus: blockStatus)
    }

    /// Fetches a block header by block ID.
    /// - Parameter id: The block ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getBlockHeaderById(id: Flow.ID) async throws -> Flow.BlockHeader {
        try await client.getBlockHeaderById(id: id)
    }

    /// Fetches a block header by block height.
    /// - Parameter height: The block height.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getBlockHeaderByHeight(height: UInt64) async throws -> Flow.BlockHeader {
        try await client.getBlockHeaderByHeight(height: height)
    }

    /// Fetches the latest block, selected by block status.
    /// - Parameter blockStatus: Whether to use the latest finalized or sealed block. Defaults to `.final`.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getLatestBlock(
        blockStatus: Flow.BlockStatus = .final
    ) async throws -> Flow.Block {
        try await client.getLatestBlock(blockStatus: blockStatus)
    }

    /// Fetches the latest block, selected by a sealed flag.
    /// - Parameter sealed: When `true`, returns the latest sealed block; otherwise the latest finalized block. Defaults to `true`.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getLatestBlock(
        sealed: Bool = true
    ) async throws -> Flow.Block {
        try await client.getLatestBlock(sealed: sealed)
    }

    /// Fetches a block by ID.
    /// - Parameter id: The block ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getBlockById(id: Flow.ID) async throws -> Flow.Block {
        try await client.getBlockById(id: id)
    }

    /// Fetches a block by height.
    /// - Parameter height: The block height.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getBlockByHeight(height: UInt64) async throws -> Flow.Block {
        try await client.getBlockByHeight(height: height)
    }

    /// Fetches a collection by ID.
    /// - Parameter id: The collection ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getCollectionById(id: Flow.ID) async throws -> Flow.Collection {
        try await client.getCollectionById(id: id)
    }

    /// Submits a signed transaction to the network.
    /// - Parameter transaction: The signed transaction.
    /// - Returns: The transaction ID. This confirms submission only; use `getTransactionResultById(id:)` to check execution.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func sendTransaction(
        transaction: Flow.Transaction
    ) async throws -> Flow.ID {
        try await client.sendTransaction(transaction: transaction)
    }

    /// Fetches a transaction by ID.
    /// - Parameter id: The transaction ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getTransactionById(id: Flow.ID) async throws -> Flow.Transaction {
        try await client.getTransactionById(id: id)
    }

    /// Fetches the result of a transaction, including its status and emitted events.
    /// - Parameter id: The transaction ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getTransactionResultById(id: Flow.ID) async throws -> Flow.TransactionResult {
        try await client.getTransactionResultById(id: id)
    }

    /// Fetches an account at the latest block.
    /// - Parameters:
    ///   - address: The account address.
    ///   - blockStatus: Whether to use the latest finalized or sealed block. Defaults to `.final`.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getAccountAtLatestBlock(
        address: Flow.Address,
        blockStatus: Flow.BlockStatus = .final
    ) async throws -> Flow.Account {
        try await client.getAccountAtLatestBlock(address: address, blockStatus: blockStatus)
    }

    /// Fetches an account at the latest block, using the address as a string.
    /// - Parameters:
    ///   - address: The account address as a hex string.
    ///   - blockStatus: Whether to use the latest finalized or sealed block. Defaults to `.final`.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getAccountAtLatestBlock(
        address: String,
        blockStatus: Flow.BlockStatus = .final
    ) async throws -> Flow.Account {
        try await client.getAccountAtLatestBlock(address: address, blockStatus: blockStatus)
    }

    /// Fetches an account as of a given block height.
    /// - Parameters:
    ///   - address: The account address.
    ///   - height: The block height.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getAccountByBlockHeight(
        address: Flow.Address,
        height: UInt64
    ) async throws -> Flow.Account {
        try await client.getAccountByBlockHeight(address: address, height: height)
    }

    /// Runs a read-only Cadence script against the latest block.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - arguments: The script arguments.
    ///   - blockStatus: Whether to use the latest finalized or sealed block. Defaults to `.final`.
    /// - Returns: The script response.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func executeScriptAtLatestBlock(
        script: Flow.Script,
        arguments: [Flow.Argument],
        blockStatus: Flow.BlockStatus = .final
    ) async throws -> Flow.ScriptResponse {
        try await client.executeScriptAtLatestBlock(
            script: script,
            arguments: arguments,
            blockStatus: blockStatus
        )
    }

    /// Runs a read-only Cadence script against the block with the given ID.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - blockId: The block ID.
    ///   - arguments: The script arguments.
    /// - Returns: The script response.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func executeScriptAtBlockId(
        script: Flow.Script,
        blockId: Flow.ID,
        arguments: [Flow.Argument]
    ) async throws -> Flow.ScriptResponse {
        try await client.executeScriptAtBlockId(
            script: script,
            blockId: blockId,
            arguments: arguments
        )
    }

    /// Runs a read-only Cadence script against the block at the given height.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - height: The block height.
    ///   - arguments: The script arguments.
    /// - Returns: The script response.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func executeScriptAtBlockHeight(
        script: Flow.Script,
        height: UInt64,
        arguments: [Flow.Argument]
    ) async throws -> Flow.ScriptResponse {
        try await client.executeScriptAtBlockHeight(
            script: script,
            height: height,
            arguments: arguments
        )
    }

    /// Fetches events of one type over a range of block heights.
    /// - Parameters:
    ///   - type: The fully qualified event type, for example `A.1654653399040a61.FlowToken.TokensDeposited`.
    ///   - range: The inclusive range of block heights.
    /// - Returns: The events grouped per block.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getEventsForHeightRange(
        type: String,
        range: ClosedRange<UInt64>
    ) async throws -> [Flow.Event.Result] {
        try await client.getEventsForHeightRange(type: type, range: range)
    }

    /// Fetches events of one type from specific blocks.
    /// - Parameters:
    ///   - type: The fully qualified event type.
    ///   - ids: The IDs of the blocks to search.
    /// - Returns: The events grouped per block.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getEventsForBlockIds(
        type: String,
        ids: Set<Flow.ID>
    ) async throws -> [Flow.Event.Result] {
        try await client.getEventsForBlockIds(type: type, ids: ids)
    }

    /// Fetches the chain ID reported by the connected node.
    /// - Returns: The node's chain ID.
    /// - Throws: Errors thrown by the underlying access client, such as network or decoding failures.
    public func getNetworkParameters() async throws -> Flow.ChainID {
        try await client.getNetworkParameters()
    }
}
