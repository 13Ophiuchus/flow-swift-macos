import Foundation

/// Shared actor entry points used by the Flow SDK.
public enum FlowActors {
    /// The shared actor that manages the current access API client.
    public static let access = FlowAccessActor.shared
    /// The shared WebSocket coordination actor.
    public static let websocket = FlowWebSocketCenter.shared
    /// The shared actor that stores SDK configuration.
    public static let config = FlowConfigActor.shared
    /// The shared cryptography actor.
    public static let crypto = FlowCryptoActor.shared
}

/// An SDK facade for network configuration, access clients, and transaction-status helpers.
public final class Flow: @unchecked Sendable {
    /// The shared Flow facade, isolated to `FlowActor`.
    @FlowActor
    public static let shared = Flow()

    /// The default user-agent string exposed by this facade.
    public let defaultUserAgent = userAgent

    // Not exposed as mutable public API; internal use only.
    var addressRegisterStorage = ContractAddressRegister()

    /// A new JSON encoder configured to sort object keys.
    public var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }

    /// A new JSON decoder with its default configuration.
    public var decoder: JSONDecoder { JSONDecoder() }

    /// Creates a facade that uses the shared SDK actors.
    public init() {}

    // MARK: - Config

    /// The chain identifier currently stored in the shared configuration actor.
    public var chainID: ChainID {
        get async { await FlowActors.config.chainID }
    }

    /// Configures the shared access actor for a chain and synchronizes the shared configuration.
    /// - Parameter chainID: The chain to use.
    public func configure(chainID: ChainID) async {
        // syncConfig: true — this is the production entry point; keep
        // FlowActors.config in sync so Flow.chainID reflects the new chain.
        await FlowActors.access.configure(chainID: chainID, accessAPI: nil, syncConfig: true)
    }

    /// Configures a custom access client and synchronizes the shared chain configuration.
    /// - Parameters:
    ///   - chainID: The chain associated with the client.
    ///   - accessAPI: The access client to use.
    public func configure(chainID: ChainID, accessAPI: FlowAccessProtocol) async {
        await FlowActors.access.configure(chainID: chainID, accessAPI: accessAPI, syncConfig: true)
    }

    /// Creates an HTTP access client for a chain without replacing the shared client.
    /// - Parameter chainID: The chain the new client should use.
    /// - Returns: An HTTP access API client.
    public func createHTTPAccessAPI(chainID: ChainID) -> FlowAccessProtocol {
        FlowHTTPAPI(chainID: chainID)
    }

    /// The current access client managed by the shared access actor.
    public var accessAPI: FlowAccessProtocol {
        get async { await FlowActors.access.currentClient }
    }

    /// The shared WebSocket coordination actor.
    public var websocketCenter: FlowWebSocketCenter {
        FlowActors.websocket
    }
}

// High-level helpers; already safe because heavy work is in actors.
/// High-level transaction-status and account-lookup helpers isolated to `FlowActor`.
@FlowActor
public extension Flow {
    /// Waits for a transaction status by delegating to the transaction identifier’s waiting helper.
    /// - Parameters:
    ///   - transactionId: The transaction to observe.
    ///   - status: The requested transaction status.
    ///   - timeout: The timeout interval, in seconds, passed to the waiting helper. Defaults to 60.
    /// - Returns: The transaction result returned by the waiting helper.
    /// - Throws: Any error thrown by the waiting helper.
    func once(
        _ transactionId: Flow.ID,
        status: Flow.Transaction.Status,
        timeout: TimeInterval = 60
    ) async throws -> Flow.TransactionResult {
        try await transactionId.once(status: status, timeout: timeout)
    }

    /// Waits for the finalized transaction status using the default timeout.
    /// - Parameter transactionId: The transaction to observe.
    /// - Returns: The transaction result returned by the waiting helper.
    /// - Throws: Any error thrown by the waiting helper.
    func onceFinalized(_ transactionId: Flow.ID) async throws -> Flow.TransactionResult {
        try await once(transactionId, status: .finalized)
    }

    /// Waits for the executed transaction status using the default timeout.
    /// - Parameter transactionId: The transaction to observe.
    /// - Returns: The transaction result returned by the waiting helper.
    /// - Throws: Any error thrown by the waiting helper.
    func onceExecuted(_ transactionId: Flow.ID) async throws -> Flow.TransactionResult {
        try await once(transactionId, status: .executed)
    }

    /// Waits for the sealed transaction status using the default timeout.
    /// - Parameter transactionId: The transaction to observe.
    /// - Returns: The transaction result returned by the waiting helper.
    /// - Throws: Any error thrown by the waiting helper.
    func onceSealed(_ transactionId: Flow.ID) async throws -> Flow.TransactionResult {
        try await once(transactionId, status: .sealed)
    }

    /// Checks whether an account lookup succeeds at the latest final block on a network.
    ///
    /// This checks account lookup success rather than address syntax alone.
    /// Any lookup error, including a network error, produces `false`.
    /// - Parameters:
    ///   - address: The account address to look up.
    ///   - network: The network to query. Defaults to mainnet.
    /// - Returns: `true` if the account lookup succeeds; otherwise, `false`.
    func isAddressVaildate(
        address: Flow.Address,
        network: Flow.ChainID = .mainnet
    ) async -> Bool {
        do {
            let accessAPI = createHTTPAccessAPI(chainID: network)
            _ = try await accessAPI.getAccountAtLatestBlock(
                address: address,
                blockStatus: .final
            )
            return true
        } catch {
            return false
        }
    }
}
