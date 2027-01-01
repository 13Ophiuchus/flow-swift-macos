//
//  FlowHTTPClient.swift
//  Flow
//
//  Created by Hao Fu on 24/4/2025.
//  Edited for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-23.
//

import Foundation
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// HTTP implementation of the Flow access API, using URLSession.
/// Concurrency-safe via actor isolation.
public actor FlowHTTPAPI: FlowAccessProtocol {
    /// The shared HTTP client, configured for mainnet.
    public static let client = FlowHTTPAPI()

    /// The chain this client talks to. It selects the HTTP node and the address set used to resolve script imports.
    public var chainID: Flow.ChainID

    /// Creates an HTTP client for a chain.
    /// - Parameter chainID: The chain to connect to. Defaults to `.mainnet`.
    public init(chainID: Flow.ChainID = .mainnet) {
        self.chainID = chainID
    }

    // MARK: - Core request/decoding

    /// Decode helper with Flow's JSON settings and 400-error mapping.
    /// - Throws: Decoding errors or API errors.
    public static func decode<T: Decodable>(
        _ data: Data,
        response: URLResponse? = nil
    ) throws -> T {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSS'Z'"
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = TimeZone(secondsFromGMT: 0)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .formatted(dateFormatter)
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        if let httpResponse = response as? HTTPURLResponse,
           httpResponse.statusCode == 400
        {
            let errorModel = try decoder.decode(ErrorResponse.self, from: data)
            throw Flow.FError.customError(msg: errorModel.message)
        }

        return try decoder.decode(T.self, from: data)
    }

    /// Low-level HTTP request wrapper.
    @FlowActor private func request<T: Decodable, U: TargetType>(_ target: U) async throws -> T {
        await FlowLogger.shared
            .log(.debug, message: "Starting request to: \(target.path)")

        guard
            let baseURL = await chainID.defaultHTTPNode.url,
            var urlComponents = URLComponents(string: baseURL.absoluteString),
            case let .requestParameters(parameters, body: body) = target.task
        else {
            await FlowLogger.shared
                .log(.error, message: "Invalid URL configuration")
            throw Flow.FError.urlInvaild
        }

        await FlowLogger.shared
            .log(.debug, message: "Request parameters: \(String(describing: parameters))")

        if let bodyObject = body {
            await FlowLogger.shared
                .log(.debug, message: "Request body: \(String(describing: bodyObject))")
        }

        urlComponents.path = target.path

        if let parametersList = parameters, !parametersList.isEmpty {
            urlComponents.queryItems = parametersList.compactMap { key, value in
                URLQueryItem(name: key, value: value)
            }
        }

        guard let url = urlComponents.url else {
            throw Flow.FError.urlInvaild
        }

        var request = URLRequest(url: url)
        request.httpMethod = target.method.rawValue

        if let bodyObject = body {
            let encoder = JSONEncoder()
            encoder.keyEncodingStrategy = .convertToSnakeCase
            let data = try encoder.encode(AnyEncodable(bodyObject))
            request.httpBody = data
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(
                Flow.shared.defaultUserAgent,
                forHTTPHeaderField: "User-Agent"
            )
        }

        if let headers = target.headers {
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse {
            await FlowLogger.shared
                .log(.debug, message: "Response status code: \(httpResponse.statusCode)")
        }

        if let jsonString = String(data: data, encoding: .utf8) {
            await FlowLogger.shared
                .log(.debug, message: "Response \(jsonString)")
        }

        do {
            let result: T = try FlowHTTPAPI.decode(data, response: response)
            await FlowLogger.shared
                .log(.debug, message: "Successfully decoded response of type: \(T.self)")
            return result
        } catch {
            await FlowLogger.shared
                .log(.error, message: "Decoding error: \(error)")
            throw error
        }
    }

    // MARK: - FlowAccessProtocol

    /// Checks that the node is reachable by fetching the latest block header.
    /// - Returns: `true` if a header with a height above zero is returned; `false` if the response is empty or the height is zero.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func ping() async throws -> Bool {
        let result: [Flow.BlockHeaderResponse] = try await request(Flow.AccessEndpoint.ping)
        guard let block = result.first else {
            return false
        }
        return block.header.height > 0
    }

    /// Fetches the chain ID reported by the node.
    /// - Returns: The node's chain ID.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getNetworkParameters() async throws -> Flow.ChainID {
        let result: Flow.NetworkResponse = try await request(Flow.AccessEndpoint.getNetwork)
        return result.chainId
    }

    /// Fetches the header of the latest block.
    /// - Parameter blockStatus: Whether to use the latest finalized or sealed block.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getLatestBlockHeader(
        blockStatus: Flow.BlockStatus
    ) async throws -> Flow.BlockHeader {
        let result: [Flow.BlockHeaderResponse] = try await request(
            Flow.AccessEndpoint.getLatestBlockHeader(blockStatus: blockStatus)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.header
    }

    /// Fetches a block header by block ID.
    /// - Parameter id: The block ID.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getBlockHeaderById(id: Flow.ID) async throws -> Flow.BlockHeader {
        let result: [Flow.BlockHeaderResponse] = try await request(
            Flow.AccessEndpoint.getBlockById(id: id)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.header
    }

    /// Fetches a block header by block height.
    /// - Parameter height: The block height.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getBlockHeaderByHeight(height: UInt64) async throws -> Flow.BlockHeader {
        let result: [Flow.BlockHeaderResponse] = try await request(
            Flow.AccessEndpoint.getBlockByHeight(height: height)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.header
    }

    /// Fetches the latest block.
    /// - Parameter blockStatus: Whether to use the latest finalized or sealed block.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getLatestBlock(
        blockStatus: Flow.BlockStatus
    ) async throws -> Flow.Block {
        let result: [Flow.BlockResponse] = try await request(
            Flow.AccessEndpoint.getLatestBlock(blockStatus: blockStatus)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.toFlowBlock()
    }

    /// Fetches a block by ID.
    /// - Parameter id: The block ID.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getBlockById(id: Flow.ID) async throws -> Flow.Block {
        let result: [Flow.BlockResponse] = try await request(
            Flow.AccessEndpoint.getBlockById(id: id)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.toFlowBlock()
    }

    /// Fetches a block by height.
    /// - Parameter height: The block height.
    /// - Throws: `Flow.FError.invaildResponse` if the node returns no result, or request errors.
    public func getBlockByHeight(height: UInt64) async throws -> Flow.Block {
        let result: [Flow.BlockResponse] = try await request(
            Flow.AccessEndpoint.getBlockByHeight(height: height)
        )
        guard let block = result.first else {
            throw Flow.FError.invaildResponse
        }
        return block.toFlowBlock()
    }

    /// Fetches a collection by ID.
    /// - Parameter id: The collection ID.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getCollectionById(id: Flow.ID) async throws -> Flow.Collection {
        try await request(Flow.AccessEndpoint.getCollectionById(id: id))
    }

    /// Submits a signed transaction to the network.
    /// - Parameter transaction: The signed transaction.
    /// - Returns: The transaction ID. This confirms submission only, not execution.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func sendTransaction(
        transaction: Flow.Transaction
    ) async throws -> Flow.ID {
        let result: Flow.TransactionIdResponse = try await request(
            Flow.AccessEndpoint.sendTransaction(transaction: transaction)
        )
        return result.id
    }

    /// Fetches a transaction by ID.
    /// - Parameter id: The transaction ID.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getTransactionById(id: Flow.ID) async throws -> Flow.Transaction {
        try await request(Flow.AccessEndpoint.getTransactionById(id: id))
    }

    /// Fetches the result of a transaction, including its status and events.
    /// - Parameter id: The transaction ID.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getTransactionResultById(
        id: Flow.ID
    ) async throws -> Flow.TransactionResult {
        try await request(Flow.AccessEndpoint.getTransactionResultById(id: id))
    }

    /// Fetches an account at the latest block.
    /// - Parameters:
    ///   - address: The account address.
    ///   - blockStatus: Whether to use the latest finalized or sealed block.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getAccountAtLatestBlock(
        address: Flow.Address,
        blockStatus: Flow.BlockStatus
    ) async throws -> Flow.Account {
        try await request(
            Flow.AccessEndpoint.getAccountAtLatestBlock(
                address: address,
                blockStatus: blockStatus
            )
        )
    }

    /// Fetches an account as of a given block height.
    /// - Parameters:
    ///   - address: The account address.
    ///   - height: The block height.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getAccountByBlockHeight(
        address: Flow.Address,
        height: UInt64
    ) async throws -> Flow.Account {
        try await request(
            Flow.AccessEndpoint.getAccountByBlockHeight(address: address, height: height)
        )
    }

    /// Runs a read-only Cadence script against the latest block.
    ///
    /// Import placeholders in the script are resolved for this client's `chainID` before it is sent.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - arguments: The script arguments.
    ///   - blockStatus: Whether to use the latest finalized or sealed block.
    /// - Returns: The script response.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func executeScriptAtLatestBlock(
        script: Flow.Script,
        arguments: [Flow.Argument],
        blockStatus: Flow.BlockStatus
    ) async throws -> Flow.ScriptResponse {
        let resolvedScript = await Flow.shared.addressRegisterStorage.resolveImports(
            in: script.text,
            for: chainID
        )
        return try await request(
            Flow.AccessEndpoint.executeScriptAtLatestBlock(
                script: .init(text: resolvedScript),
                arguments: arguments,
                blockStatus: blockStatus
            )
        )
    }

    /// Runs a read-only Cadence script against the block with the given ID.
    ///
    /// Import placeholders in the script are resolved for this client's `chainID` before it is sent.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - blockId: The block ID.
    ///   - arguments: The script arguments.
    /// - Returns: The script response.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func executeScriptAtBlockId(
        script: Flow.Script,
        blockId: Flow.ID,
        arguments: [Flow.Argument]
    ) async throws -> Flow.ScriptResponse {
        let resolvedScript = await Flow.shared.addressRegisterStorage.resolveImports(
            in: script.text,
            for: chainID
        )
        return try await request(
            Flow.AccessEndpoint.executeScriptAtBlockId(
                script: .init(text: resolvedScript),
                blockId: blockId,
                arguments: arguments
            )
        )
    }

    /// Runs a read-only Cadence script against the block at the given height.
    ///
    /// Import placeholders in the script are resolved for this client's `chainID` before it is sent.
    /// - Parameters:
    ///   - script: The Cadence script.
    ///   - height: The block height.
    ///   - arguments: The script arguments.
    /// - Returns: The script response.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func executeScriptAtBlockHeight(
        script: Flow.Script,
        height: UInt64,
        arguments: [Flow.Argument]
    ) async throws -> Flow.ScriptResponse {
        let resolvedScript = await Flow.shared.addressRegisterStorage.resolveImports(
            in: script.text,
            for: chainID
        )
        return try await request(
            Flow.AccessEndpoint.executeScriptAtBlockHeight(
                script: .init(text: resolvedScript),
                height: height,
                arguments: arguments
            )
        )
    }

    /// Fetches events of one type over a range of block heights.
    /// - Parameters:
    ///   - type: The fully qualified event type.
    ///   - range: The inclusive range of block heights.
    /// - Returns: The events grouped per block.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getEventsForHeightRange(
        type: String,
        range: ClosedRange<UInt64>
    ) async throws -> [Flow.Event.Result] {
        try await request(
            Flow.AccessEndpoint.getEventsForHeightRange(type: type, range: range)
        )
    }

    /// Fetches events of one type from specific blocks.
    /// - Parameters:
    ///   - type: The fully qualified event type.
    ///   - ids: The IDs of the blocks to search.
    /// - Returns: The events grouped per block.
    /// - Throws: Errors from the request, such as a non-2xx response, a 400 error message from the node, or a decoding failure.
    public func getEventsForBlockIds(
        type: String,
        ids: Set<Flow.ID>
    ) async throws -> [Flow.Event.Result] {
        try await request(
            Flow.AccessEndpoint.getEventsForBlockIds(type: type, ids: ids)
        )
    }

    // MARK: - Internal models

    private struct ErrorResponse: Decodable {
        let message: String
    }
}
