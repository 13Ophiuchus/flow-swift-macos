//
//  WebSocketRequest.swift
//  Flow
//
//  Created by Hao Fu on 30/4/2025.
//  Edited for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-19.
//

import Foundation

public extension Flow {
    // MARK: - WebSocket transaction response / bridge

    /// A transaction status update as decoded from the WebSocket JSON, before conversion to `Flow.TransactionResult`.
    struct WSTransactionResponse: Decodable, Sendable {
        /// The transaction status.
        public let status: Flow.Transaction.Status
        /// The numeric status code of the execution (`status_code` in JSON).
        public let statusCode: Int
        /// The execution error message, or `nil` when there was none (`error_message` in JSON).
        public let errorMessage: String?
        /// The ID of the block that contains the transaction, as a hex string, or `nil` if not yet known (`block_id` in JSON).
        public let blockId: String?
        /// The computation used by the transaction, as a string, or `nil` if not reported (`computation_used` in JSON).
        public let computationUsed: String?
        /// The events emitted by the transaction.
        public let events: [Flow.Event]

        private enum CodingKeys: String, CodingKey {
            case status
            case statusCode = "status_code"
            case errorMessage = "error_message"
            case blockId = "block_id"
            case computationUsed = "computation_used"
            case events
        }

        /// Bridge to the public `TransactionResult` model.
        public func asTransactionResult() throws -> Flow.TransactionResult {
            // Require a block id – this should always be present once the
            // transaction has reached a meaningful state.
            guard let blockIdHex = blockId else {
                throw Flow.FError.customError(msg: "Missing block_id in WebSocket transaction result")
            }

            let id = Flow.ID(hex: blockIdHex)
            let used = computationUsed ?? "0"

            return Flow.TransactionResult(
                status: status,
                errorMessage: errorMessage ?? "",
                events: events,
                statusCode: statusCode,
                blockId: id,
                computationUsed: used
            )
        }
    }

    /// Convenience namespace for WebSocket-specific helpers.
    enum WebSocketRequest {
        /// Convert a raw `WSTransactionResponse` (as decoded from WebSocket JSON)
        /// into the canonical `Flow.TransactionResult`.
        ///
        /// This keeps all JSON-shape knowledge at the edge of the system while
        /// the rest of the SDK works only with `TransactionResult`.
        static func makeTransactionResult(from ws: Flow.WSTransactionResponse) throws -> Flow.TransactionResult {
            try ws.asTransactionResult()
        }
    }

    // MARK: - Block / account streaming types

    /// Block status used in websocket arguments.
    enum WebSocketBlockStatus: String, Codable, Sendable {
        case finalized
        case sealed
    }

    /// Transaction status request arguments (`transaction_statuses` topic).
    struct WebSocketTransactionStatusRequest: Encodable, Sendable {
        /// The ID of the transaction to follow, as a hex string (`tx_id` in JSON).
        public let txId: String

        private enum CodingKeys: String, CodingKey {
            case txId = "tx_id"
        }

        /// Creates a request.
        /// - Parameter txId: The transaction ID as a hex string.
        public init(txId: String) {
            self.txId = txId
        }
    }

    /// Block digests arguments (for `blocks` / `block_digests` topics).
    struct WebSocketBlockDigestArguments: Encodable, Sendable {
        /// Whether to stream finalized or sealed blocks (`block_status` in JSON).
        public let blockStatus: WebSocketBlockStatus
        /// The block height to start streaming from, or `nil` to start from the latest block (`start_block_height` in JSON).
        public let startBlockHeight: String?
        /// The ID of the block to start streaming from, or `nil` to start from the latest block (`start_block_id` in JSON).
        public let startBlockId: String?

        private enum CodingKeys: String, CodingKey {
            case blockStatus = "block_status"
            case startBlockHeight = "start_block_height"
            case startBlockId = "start_block_id"
        }

        /// Creates block digest arguments.
        /// - Parameters:
        ///   - blockStatus: Whether to stream finalized or sealed blocks.
        ///   - startBlockHeight: The block height to start from. Defaults to `nil`.
        ///   - startBlockId: The ID of the block to start from. Defaults to `nil`.
        public init(
            blockStatus: WebSocketBlockStatus,
            startBlockHeight: String? = nil,
            startBlockId: String? = nil
        ) {
            self.blockStatus = blockStatus
            self.startBlockHeight = startBlockHeight
            self.startBlockId = startBlockId
        }
    }

    /// Account status response for account-specific streaming topics.
    struct WebSocketAccountStatusResponse: Codable, Sendable {
        /// The ID of the block these events belong to (`block_id` in JSON).
        public let blockId: String
        /// The height of the block, as a string.
        public let height: String
        /// The account events in the block, keyed by account (`account_events` in JSON).
        public let accountEvents: [String: [WebSocketAccountStatusEvent]]

        private enum CodingKeys: String, CodingKey {
            case blockId = "block_id"
            case height
            case accountEvents = "account_events"
        }

        /// Creates an account status response.
        /// - Parameters:
        ///   - blockId: The block ID.
        ///   - height: The block height.
        ///   - accountEvents: The account events, keyed by account.
        public init(
            blockId: String,
            height: String,
            accountEvents: [String: [WebSocketAccountStatusEvent]]
        ) {
            self.blockId = blockId
            self.height = height
            self.accountEvents = accountEvents
        }
    }

    /// Single account status event, matching the WebSocket event shape.
    struct WebSocketAccountStatusEvent: Codable, Sendable {
        /// The event type identifier.
        public let type: String
        /// The ID of the transaction that emitted the event (`transaction_id` in JSON).
        public let transactionId: String
        /// The index of the transaction within its block (`transaction_index` in JSON).
        public let transactionIndex: String
        /// The index of the event within its transaction (`event_index` in JSON).
        public let eventIndex: String
        /// The event payload as sent by the node.
        public let payload: String

        private enum CodingKeys: String, CodingKey {
            case type
            case transactionId = "transaction_id"
            case transactionIndex = "transaction_index"
            case eventIndex = "event_index"
            case payload
        }

        /// Creates an account status event.
        /// - Parameters:
        ///   - type: The event type identifier.
        ///   - transactionId: The transaction ID.
        ///   - transactionIndex: The transaction index within its block.
        ///   - eventIndex: The event index within its transaction.
        ///   - payload: The event payload.
        public init(
            type: String,
            transactionId: String,
            transactionIndex: String,
            eventIndex: String,
            payload: String
        ) {
            self.type = type
            self.transactionId = transactionId
            self.transactionIndex = transactionIndex
            self.eventIndex = eventIndex
            self.payload = payload
        }
    }
}
