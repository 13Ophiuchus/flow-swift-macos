import Foundation

//
//  FlowTransaction
//
//  Copyright 2022 Outblock Pty Ltd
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
//  Edited for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-19.

import BigInt

#if canImport(SwiftUI)
    #if canImport(SwiftUI)
        #if canImport(SwiftUI)
            #if canImport(SwiftUI)
                #if canImport(SwiftUI)
                    import SwiftUI
                #endif
            #endif
        #endif
    #endif
#endif

// TODO: Add doc
public extension Flow {
    /// The data structure of Transaction
    struct Transaction: Sendable {
        /// A valid cadence script.
        public var script: Script

        /// Any arguments to the script if needed should be supplied via a function that returns an array of arguments.
        public var arguments: [Argument]

        /// The ID of the block to execute the interaction at.
        public var referenceBlockId: ID

        /// Compute (Gas) limit for query. Read the documentation about computation cost for information about how computation cost is calculated on Flow.
        /// More detail here: https://docs.onflow.org/flow-go-sdk/building-transactions/#gas-limit
        public var gasLimit: BigUInt

        /// The valid key of proposer role.
        public var proposalKey: TransactionProposalKey

        /// The address of payer
        public var payer: Address

        /// The list of authorizer's address
        public var authorizers: [Address]

        /// The list of payload signature
        public var payloadSignatures: [TransactionSignature] = []

        /// The list of envelope signature
        public var envelopeSignatures: [TransactionSignature] = []

        /// Creates a transaction with a `BigUInt` gas limit.
        ///
        /// - Parameters:
        ///   - script: The Cadence script to run.
        ///   - arguments: The arguments passed to the script, in order.
        ///   - referenceBlockId: The ID of the reference block the transaction is built against.
        ///   - gasLimit: The computation (gas) limit.
        ///   - proposalKey: The proposal key, which provides the sequence number.
        ///   - payer: The account that pays for the transaction.
        ///   - authorizers: The accounts that authorize the transaction.
        ///   - payloadSignatures: Existing payload signatures. Defaults to none.
        ///   - envelopeSignatures: Existing envelope signatures. Defaults to none.
        public init(
            script: Flow.Script,
            arguments: [Flow.Argument],
            referenceBlockId: Flow.ID,
            gasLimit: BigUInt,
            proposalKey: Flow.TransactionProposalKey,
            payer: Flow.Address,
            authorizers: [Flow.Address],
            payloadSignatures: [Flow.TransactionSignature] = [],
            envelopeSignatures: [Flow.TransactionSignature] = []
        ) {
            self.script = script
            self.arguments = arguments
            self.referenceBlockId = referenceBlockId
            self.gasLimit = gasLimit
            self.proposalKey = proposalKey
            self.payer = payer
            self.authorizers = authorizers
            self.payloadSignatures = payloadSignatures
            self.envelopeSignatures = envelopeSignatures
        }

        /// Creates a transaction with a `UInt64` gas limit.
        ///
        /// - Parameters:
        ///   - script: The Cadence script to run.
        ///   - arguments: The arguments passed to the script, in order.
        ///   - referenceBlockId: The ID of the reference block the transaction is built against.
        ///   - gasLimit: The computation (gas) limit.
        ///   - proposalKey: The proposal key, which provides the sequence number.
        ///   - payer: The account that pays for the transaction.
        ///   - authorizers: The accounts that authorize the transaction.
        ///   - payloadSignatures: Existing payload signatures. Defaults to none.
        ///   - envelopeSignatures: Existing envelope signatures. Defaults to none.
        public init(
            script: Flow.Script,
            arguments: [Flow.Argument],
            referenceBlockId: Flow.ID,
            gasLimit: UInt64,
            proposalKey: Flow.TransactionProposalKey,
            payer: Flow.Address,
            authorizers: [Flow.Address],
            payloadSignatures: [Flow.TransactionSignature] = [],
            envelopeSignatures: [Flow.TransactionSignature] = []
        ) {
            self.script = script
            self.arguments = arguments
            self.referenceBlockId = referenceBlockId
            self.gasLimit = BigUInt(gasLimit)
            self.proposalKey = proposalKey
            self.payer = payer
            self.authorizers = authorizers
            self.payloadSignatures = payloadSignatures
            self.envelopeSignatures = envelopeSignatures
        }

        /// Returns a copy of the transaction with the supplied values replacing the current ones.
        ///
        /// Any parameter left as `nil` keeps the transaction's current value.
        ///
        /// - Parameters:
        ///   - script: A replacement script.
        ///   - arguments: Replacement arguments.
        ///   - referenceBlockId: A replacement reference block ID.
        ///   - gasLimit: A replacement gas limit.
        ///   - proposalKey: A replacement proposal key.
        ///   - payer: A replacement payer.
        ///   - authorizers: Replacement authorizers.
        ///   - payloadSignatures: Replacement payload signatures.
        ///   - envelopeSignatures: Replacement envelope signatures.
        /// - Returns: The updated transaction. The receiver is not modified.
        public func buildUpOn(
            script: Flow.Script? = nil,
            arguments: [Flow.Argument]? = nil,
            referenceBlockId: Flow.ID? = nil,
            gasLimit: BigUInt? = nil,
            proposalKey: Flow.TransactionProposalKey? = nil,
            payer: Flow.Address? = nil,
            authorizers: [Flow.Address]? = nil,
            payloadSignatures: [Flow.TransactionSignature]? = nil,
            envelopeSignatures: [Flow.TransactionSignature]? = nil
        ) -> Transaction {
            Transaction(
                script: script ?? self.script,
                arguments: arguments ?? self.arguments,
                referenceBlockId: referenceBlockId ?? self.referenceBlockId,
                gasLimit: gasLimit ?? self.gasLimit,
                proposalKey: proposalKey ?? self.proposalKey,
                payer: payer ?? self.payer,
                authorizers: authorizers ?? self.authorizers,
                payloadSignatures: payloadSignatures ?? self.payloadSignatures,
                envelopeSignatures: envelopeSignatures ?? self.envelopeSignatures
            )
        }

        /// RLP Encoded data of Envelope
        public var encodedEnvelope: Data? {
            RLP.encode(payloadEnvelope.rlpList)
        }

        /// RLP Encoded data of Envelope in hex string
        public var envelopeMessage: String? {
            guard let data = RLP.encode(payloadEnvelope.rlpList) else { return nil }
            return data.hexValue
        }

        /// RLP Encoded data of Envelope with `DomainTag.transaction` prefix
        public var signableEnvelope: Data? {
            guard let data = RLP.encode(payloadEnvelope.rlpList) else { return nil }
            return DomainTag.transaction.normalize + data
        }

        /// RLP Encoded data of Payload
        public var encodedPayload: Data? {
            RLP.encode(payload.rlpList)
        }

        /// RLP Encoded data of Payload in hex string
        public var payloadMessage: String? {
            guard let data = RLP.encode(payload.rlpList) else { return nil }
            return data.hexValue
        }

        /// RLP Encoded data of Payload with `DomainTag.transaction` prefix
        public var signablePlayload: Data? {
            guard let data = RLP.encode(payload.rlpList) else { return nil }
            return DomainTag.transaction.normalize + data
        }

        var payload: Transaction.Payload {
            Flow.Transaction.Payload(
                script: script.data,
                arguments: arguments.compactMap { $0.jsonData },
                referenceBlockId: referenceBlockId.data.paddingZeroLeft(blockSize: 32),
                gasLimit: gasLimit,
                proposalKeyAddress: proposalKey.address.data.paddingZeroLeft(blockSize: 8),
                proposalKeyIndex: proposalKey.keyIndex,
                proposalKeySequenceNumber: BigUInt(proposalKey.sequenceNumber),
                payerData: payer.data.paddingZeroLeft(blockSize: 8),
                authorizers: authorizers.map { $0.data.paddingZeroLeft(blockSize: 8) }
            )
        }

        var payloadEnvelope: PayloadEnvelope {
            let signatures = payloadSignatures
                .map { sig in
                    EnvelopeSignature(
                        signerIndex: signers[sig.address] ?? -1,
                        keyIndex: sig.keyIndex,
                        signature: sig.signature
                    )
                }
                .sorted(by: <)
            return PayloadEnvelope(payload: payload, payloadSignatures: signatures)
        }

        private var signers: [Address: Int] {
            var i = 0
            var signer = [Address: Int]()

            func addSigner(address: Address) {
                if !signer.keys.contains(address) {
                    signer[address] = i
                    i += 1
                }
            }
            addSigner(address: proposalKey.address)
            addSigner(address: payer)
            authorizers.forEach { addSigner(address: $0) }
            return signer
        }

        /// Replaces the transaction's script.
        ///
        /// - Parameter script: The new Cadence script.
        public mutating func updateScript(script: Flow.Script) {
            self.script = script
        }

        /// Appends a payload signature and keeps the list sorted.
        ///
        /// - Parameter signature: The signature to add.
        public mutating func addPayloadSignature(_ signature: TransactionSignature) {
            payloadSignatures.append(signature)
            payloadSignatures = payloadSignatures.sorted(by: <)
        }

        /// Adds a payload signature for a signer's key, unless one already exists for the same
        /// address and key index.
        ///
        /// The signer index is taken from the transaction's signers (proposer, payer, then
        /// authorizers) and is `-1` when the address is not one of them.
        ///
        /// - Parameters:
        ///   - address: The signing account's address.
        ///   - keyIndex: The index of the key used to sign.
        ///   - signature: The signature bytes.
        public mutating func addPayloadSignature(address: Address, keyIndex: Int, signature: Data) {
            // Avoid same signer with multiple signatures
            for sig in payloadSignatures {
                if sig.keyIndex == keyIndex && sig.address == address {
                    return
                }
            }

            payloadSignatures.append(
                TransactionSignature(
                    address: address,
                    signerIndex: signers[address] ?? -1,
                    keyIndex: keyIndex,
                    signature: signature
                )
            )
            payloadSignatures = payloadSignatures.sorted(by: <)
        }

        /// Adds an envelope signature for a signer's key, unless one already exists for the same
        /// address and key index.
        ///
        /// The signer index is taken from the transaction's signers (proposer, payer, then
        /// authorizers) and is `-1` when the address is not one of them.
        ///
        /// - Parameters:
        ///   - address: The signing account's address.
        ///   - keyIndex: The index of the key used to sign.
        ///   - signature: The signature bytes.
        public mutating func addEnvelopeSignature(address: Address, keyIndex: Int, signature: Data) {
            // Avoid same signer with multiple signatures
            for sig in envelopeSignatures {
                if sig.keyIndex == keyIndex && sig.address == address {
                    return
                }
            }

            envelopeSignatures.append(
                TransactionSignature(
                    address: address,
                    signerIndex: signers[address] ?? -1,
                    keyIndex: keyIndex,
                    signature: signature
                )
            )
            envelopeSignatures = envelopeSignatures.sorted(by: <)
        }

        /// Appends an envelope signature and keeps the list sorted.
        ///
        /// - Parameter signature: The signature to add.
        public mutating func addEnvelopeSignature(_ signature: TransactionSignature) {
            envelopeSignatures.append(signature)
            envelopeSignatures = envelopeSignatures.sorted(by: <)
        }

        func getSingerIndex(address: Flow.Address) -> Int? {
            signers.first { $0.key == address }?.value
        }
    }
}

protocol RLPEncodable {
    var rlpList: [Any] { get }
}

public extension Flow.Transaction {
    /// The transaction status
    enum Status: Int, CaseIterable, Comparable, Equatable, Codable, Sendable {
        /// The status is not known.
        case unknown = 0
        /// The transaction has been submitted and is waiting to be finalized.
        case pending = 1
        /// The transaction's block is finalized, but the transaction has not been executed yet.
        case finalized = 2
        /// The transaction has been executed, but its block is not sealed yet.
        case executed = 3
        /// The transaction's result is sealed and final.
        case sealed = 4
        /// The transaction expired before it was sealed.
        case expired = 5

        /// A capitalized, human-readable name for the status, such as `"Sealed"`.
        public var stringValue: String {
            switch self {
            case .unknown:
                return "Unknown"
            case .pending:
                return "Pending"
            case .executed:
                return "Executed"
            case .sealed:
                return "Sealed"
            case .expired:
                return "Expired"
            case .finalized:
                return "Finalized"
            }
        }

        /// Decodes a status from its string name, such as `"Sealed"`.
        ///
        /// Unrecognized names decode as `.unknown`.
        ///
        /// - Parameter decoder: The decoder to read from.
        /// - Throws: An error if the value is not a string.
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            self.init(value)
        }

        /// Creates a status from its string name, or `.unknown` if the name is not recognized.
        ///
        /// - Parameter rawString: The status name, such as `"Sealed"`.
        public init(_ rawString: String) {
            self = Status.allCases.first { $0.stringValue == rawString } ?? .unknown
        }

        /// Creates a status from its numeric value, or `.unknown` if the value is not recognized.
        ///
        /// - Parameter rawValue: The numeric status value.
        public init(_ rawValue: Int) {
            self = Status.allCases.first { $0.rawValue == rawValue } ?? .unknown
        }

        /// Orders statuses by their numeric value.
        ///
        /// - Parameters:
        ///   - lhs: The first status.
        ///   - rhs: The second status.
        /// - Returns: `true` if `lhs` has a lower numeric value than `rhs`.
        public static func < (lhs: Flow.Transaction.Status, rhs: Flow.Transaction.Status) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    /// Internal struct for payload RLP encoding
    struct Payload: RLPEncodable, Sendable {
        let script: Data
        let arguments: [Data]
        let referenceBlockId: Data
        let gasLimit: BigUInt
        let proposalKeyAddress: Data
        let proposalKeyIndex: Int
        let proposalKeySequenceNumber: BigUInt
        let payerData: Data
        let authorizers: [Data]

        var rlpList: [Any] {
            let mirror = Mirror(reflecting: self)
            return mirror.children.compactMap { $0.value }
        }
    }

    /// Internal struct for Envelope RLP encoding
    struct PayloadEnvelope: RLPEncodable, Sendable {
        var payload: Payload
        var payloadSignatures: [EnvelopeSignature]

        var rlpList: [Any] {
            [payload.rlpList, payloadSignatures.compactMap { sig in [sig.signerIndex, sig.keyIndex, sig.signature] }]
        }
    }

    /// A signature and the indexes that identify its signer and key within an envelope.
    struct EnvelopeSignature: Comparable, Equatable, Sendable {
        let signerIndex: Int
        let keyIndex: Int
        let signature: Data

        /// Orders signatures by signer index, then by key index.
        ///
        /// - Parameters:
        ///   - lhs: The first signature.
        ///   - rhs: The second signature.
        /// - Returns: `true` if `lhs` sorts before `rhs`.
        public static func < (lhs: Flow.Transaction.EnvelopeSignature, rhs: Flow.Transaction.EnvelopeSignature) -> Bool {
            if lhs.signerIndex == rhs.signerIndex {
                return lhs.keyIndex < rhs.keyIndex
            }
            return lhs.signerIndex < rhs.signerIndex
        }
    }

    /// A payload envelope together with the signatures over it.
    struct PaymentEnvelope: Sendable {
        var payloadEnvelope: PayloadEnvelope
        var envelopeSignatures: [EnvelopeSignature]
    }
}

public extension Flow {
    /// The transaction result in the chain
    struct TransactionResult: Codable, Sendable {
        /// The status of the transaction
        public let status: Transaction.Status

        /// The error message for the transaction
        public let errorMessage: String

        /// The emitted events by this transaction
        public let events: [Event]

        /// The status code of the transaction
        public let statusCode: Int

        /// The ID of the block that included this transaction
        public let blockId: ID

        /// Total computation used by this transaction (as returned by the API)
        public let computationUsed: String

        private enum CodingKeys: String, CodingKey {
            case status
            case errorMessage = "error_message"
            case events
            case statusCode = "status_code"
            case blockId = "block_id"
            case computationUsed = "computation_used"
        }

        /// Creates a transaction result.
        ///
        /// - Parameters:
        ///   - status: The status of the transaction.
        ///   - errorMessage: The error message, or an empty string when there is none.
        ///   - events: The events emitted by the transaction.
        ///   - statusCode: The status code of the transaction.
        ///   - blockId: The ID of the block that included the transaction.
        ///   - computationUsed: Total computation used, as a string.
        public init(
            status: Transaction.Status,
            errorMessage: String,
            events: [Event],
            statusCode: Int,
            blockId: ID,
            computationUsed: String
        ) {
            self.status = status
            self.errorMessage = errorMessage
            self.events = events
            self.statusCode = statusCode
            self.blockId = blockId
            self.computationUsed = computationUsed
        }

        /// Decodes a transaction result.
        ///
        /// Only `status` is required. A missing `error_message` decodes as an empty string, missing
        /// `events` as an empty array, a missing `status_code` as `0`, a missing `block_id` as a
        /// zero-filled 32-byte ID, and a missing `computation_used` as `"0"`.
        ///
        /// - Parameter decoder: The decoder to read from.
        /// - Throws: An error if `status` is missing or malformed.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            status = try container.decode(Flow.Transaction.Status.self, forKey: .status)
            // The access node omits `error_message` entirely when there is no error,
            // rather than sending an empty string or null, so this must be optional.
            errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage) ?? ""
            events = try container.decodeIfPresent([Flow.Event].self, forKey: .events) ?? []
            statusCode = try container.decodeIfPresent(Int.self, forKey: .statusCode) ?? 0
            // Early-stage statuses (e.g. Pending) may not yet have a block_id
            // populated by the access node, so fall back to a zero-filled ID.
            blockId = try container.decodeIfPresent(Flow.ID.self, forKey: .blockId)
                ?? Flow.ID(data: Data(repeating: 0, count: 32))
            computationUsed = try container.decodeIfPresent(String.self, forKey: .computationUsed) ?? "0"
        }

        /// Encodes the result using the access node's snake_case keys.
        ///
        /// - Parameter encoder: The encoder to write to.
        /// - Throws: An error if any field fails to encode.
        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(status, forKey: .status)
            try container.encode(errorMessage, forKey: .errorMessage)
            try container.encode(events, forKey: .events)
            try container.encode(statusCode, forKey: .statusCode)
            try container.encode(blockId, forKey: .blockId)
            try container.encode(computationUsed, forKey: .computationUsed)
        }

        /// The `FvmErrorCode` whose tag appears in `errorMessage`, or `nil` when there is no error or no code matches.
        public var errorCode: FvmErrorCode? {
            guard !errorMessage.isEmpty else { return nil }
            return FvmErrorCode.allCases.first { errorMessage.contains($0.errorTag) }
        }
    }

    /// The class to represent the proposer key information in the transaction
    struct TransactionProposalKey: Sendable {
        /// The address of account
        public let address: Address

        /// The index of public key in account
        public var keyIndex: Int

        /// The sequence numbers to ensure that each transaction runs at most once
        /// Similarly to transaction nonces in Ethereum
        /// If sequenceNumber is -1, fetch the lastest onchain
        public var sequenceNumber: BigInt

        /// Creates a proposal key whose sequence number is `-1`, meaning "fetch the latest on chain".
        ///
        /// - Parameters:
        ///   - address: The account address.
        ///   - keyIndex: The index of the key in the account. Defaults to `0`.
        public init(address: Flow.Address, keyIndex: Int = 0) {
            self.address = address
            self.keyIndex = keyIndex
            sequenceNumber = -1
        }

        /// Creates a proposal key with an explicit sequence number.
        ///
        /// - Parameters:
        ///   - address: The account address.
        ///   - keyIndex: The index of the key in the account. Defaults to `0`.
        ///   - sequenceNumber: The sequence number. Defaults to `-1`, meaning "fetch the latest on chain".
        public init(address: Flow.Address, keyIndex: Int = 0, sequenceNumber: Int64 = -1) {
            self.address = address
            self.keyIndex = keyIndex
            self.sequenceNumber = BigInt(sequenceNumber)
        }
    }

    /// A signature made by one key of an account, used for transaction payloads and envelopes.
    struct TransactionSignature: Comparable, Sendable {
        /// The address of the signature
        public let address: Address

        /// The index of the signed key
        public let keyIndex: Int

        /// Signature Data
        public let signature: Data

        /// Interal index for sort signature
        var signerIndex: Int

        /// Creates a signature. The internal signer index is initialized from `keyIndex`.
        ///
        /// - Parameters:
        ///   - address: The signing account's address.
        ///   - keyIndex: The index of the key used to sign.
        ///   - signature: The signature bytes.
        public init(address: Flow.Address, keyIndex: Int, signature: Data) {
            self.address = address
            signerIndex = keyIndex
            self.keyIndex = keyIndex
            self.signature = signature
        }

        /// Creates a signature with an explicit signer index.
        ///
        /// - Parameters:
        ///   - address: The signing account's address.
        ///   - signerIndex: The signer's position among the transaction's signers.
        ///   - keyIndex: The index of the key used to sign.
        ///   - signature: The signature bytes.
        public init(address: Flow.Address, signerIndex: Int, keyIndex: Int, signature: Data) {
            self.address = address
            self.signerIndex = signerIndex
            self.keyIndex = keyIndex
            self.signature = signature
        }

        /// Orders signatures by signer index, then by key index.
        ///
        /// - Parameters:
        ///   - lhs: The first signature.
        ///   - rhs: The second signature.
        /// - Returns: `true` if `lhs` sorts before `rhs`.
        public static func < (lhs: Flow.TransactionSignature, rhs: Flow.TransactionSignature) -> Bool {
            if lhs.signerIndex == rhs.signerIndex {
                return lhs.keyIndex < rhs.keyIndex
            }
            return lhs.signerIndex < rhs.signerIndex
        }

        /// Returns a copy of the signature with the supplied values replacing the current ones.
        ///
        /// Any parameter left as `nil` keeps the current value. The receiver is not modified.
        ///
        /// - Parameters:
        ///   - address: A replacement address.
        ///   - signerIndex: A replacement signer index.
        ///   - keyIndex: A replacement key index.
        ///   - signature: Replacement signature bytes.
        /// - Returns: The updated signature.
        public mutating func buildUpon(
            address: Flow.Address? = nil,
            signerIndex: Int? = nil,
            keyIndex: Int? = nil,
            signature: Data? = nil
        ) -> TransactionSignature {
            TransactionSignature(
                address: address ?? self.address,
                signerIndex: signerIndex ?? self.signerIndex,
                keyIndex: keyIndex ?? self.keyIndex,
                signature: signature ?? self.signature
            )
        }
    }
}

extension Flow.TransactionProposalKey: Codable {
    enum CodingKeys: String, CodingKey {
        case address
        case keyIndex
        case sequenceNumber
    }

    /// Encodes the address, and the key index and sequence number as strings.
    ///
    /// - Parameter encoder: The encoder to write to.
    /// - Throws: An error if any field fails to encode.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(address, forKey: .address)
        try container.encode(String(keyIndex), forKey: .keyIndex)
        try container.encode(String(sequenceNumber), forKey: .sequenceNumber)
    }

    /// Decodes a proposal key from string key index and sequence number values.
    ///
    /// A key index or sequence number that cannot be parsed decodes as `-1`.
    ///
    /// - Parameter decoder: The decoder to read from.
    /// - Throws: An error if a field is missing or has the wrong type.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        address = try container.decode(Flow.Address.self, forKey: .address)
        let keyIndex = try container.decode(String.self, forKey: .keyIndex)
        self.keyIndex = Int(keyIndex) ?? -1
        let sequenceNumber = try container.decode(String.self, forKey: .sequenceNumber)
        self.sequenceNumber = BigInt(sequenceNumber) ?? BigInt(-1)
    }
}

extension Flow.TransactionSignature: Codable {
    enum CodingKeys: String, CodingKey {
        case address
        case keyIndex
        case signature
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(address, forKey: .address)
        try container.encode(String(keyIndex), forKey: .keyIndex)
        try container.encode(signature.base64EncodedString(), forKey: .signature)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        address = try container.decode(Flow.Address.self, forKey: .address)
        let keyIndex = try container.decode(String.self, forKey: .keyIndex)
        self.keyIndex = Int(keyIndex) ?? -1
        let signatureString = try container.decode(String.self, forKey: .signature)
        signature = Data(base64Encoded: signatureString) ?? signatureString.hexValue.data
        signerIndex = -1
    }
}
