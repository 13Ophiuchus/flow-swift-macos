import Foundation

public enum CadenceType: String {
    case query
    case transaction
}

public protocol CadenceTargetType {
    /// Base64-encoded Cadence script
    var cadenceBase64: String { get }

    /// Script type (query or transaction)
    var type: CadenceType { get }

    /// Return type for decoding
    var returnType: Decodable.Type { get }

    /// Script arguments
    var arguments: [Flow.Argument] { get }
}

// MARK: - Generic execution extensions on Flow

public extension Flow {
    /// Query with generic return type.
    ///
    /// - Parameter access: The `FlowAccessActor` to use for the RPC call.
    ///   Defaults to the global `FlowActors.access` singleton for production
    ///   callers. Pass a suite-local actor in tests to avoid global state mutation.
    func query<T: Decodable>(
        _ target: CadenceTargetType,
        chainID _: Flow.ChainID = .mainnet,
        access: FlowAccessActor = FlowActors.access
    ) async throws -> T {
        guard let data = Data(base64Encoded: target.cadenceBase64) else {
            throw NSError(domain: "Invalid Cadence Base64 String", code: 9_900_001)
        }

        let script = Flow.Script(data: data)
        let api = await access.currentClient

        let response = try await api.executeScriptAtLatestBlock(
            script: script,
            arguments: target.arguments.map { $0.value }
        )

        return try response.decode()
    }

    /// Builds, signs, and sends a transaction from a `CadenceTargetType`.
    ///
    /// The target's Base64-encoded Cadence script and arguments are placed in a new
    /// transaction. The first signer supplies the proposal key, the payer, and the only
    /// authorizer, and the gas limit is fixed at 9999. The transaction is then signed with
    /// `signers` and submitted.
    ///
    /// - Note: `chainID` defaults to `.mainnet`. Pass it explicitly on any other network.
    ///
    /// - Parameters:
    ///   - target: The target that provides the Cadence script and its arguments.
    ///   - signers: The signers for the transaction. Must not be empty.
    ///   - chainID: The chain the transaction is built for. Defaults to `.mainnet`.
    ///   - access: The `FlowAccessActor` to use for the RPC call. Defaults to the global
    ///     `FlowActors.access` singleton for production callers. Pass a suite-local actor
    ///     in tests to avoid global state mutation.
    /// - Returns: The ID of the submitted transaction.
    /// - Throws: An error if the script is not valid Base64, if `signers` is empty, or if
    ///   building, signing, or sending the transaction fails.
    func sendTransaction<T: CadenceTargetType>(
        _ target: T,
        signers: [FlowSigner],
        chainID: Flow.ChainID = .mainnet,
        access: FlowAccessActor = FlowActors.access
    ) async throws -> Flow.ID {
        guard let data = Data(base64Encoded: target.cadenceBase64) else {
            throw NSError(domain: "Invalid Cadence Base64 String", code: 9_900_001)
        }

        let script = Flow.Script(data: data)

        guard let firstSigner = signers.first else {
            throw NSError(domain: "No signers provided for transaction", code: 9_900_002)
        }
        let proposalKey = Flow.TransactionProposalKey(
            address: firstSigner.address,
            keyIndex: firstSigner.keyIndex
        )

        var tx = try await buildTransaction(
            chainID: chainID,
            skipEmptyCheck: true,
            access: access
        ) {
            proposer { proposalKey }
            payer { firstSigner.address }
            authorizers { [firstSigner.address] }
            gasLimit { 9999 }
        }

        tx.script = script
        tx.arguments = target.arguments

        let signedTx = try await signTransaction(
            unsignedTransaction: tx,
            signers: signers
        )

        return try await sendTransaction(signedTransaction: signedTx, access: access)
    }
}
