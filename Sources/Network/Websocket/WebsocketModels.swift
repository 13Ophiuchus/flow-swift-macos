//
//  WebsocketModels.swift
//  Flow
//
//  Created by Hao Fu on 29/4/2025.
//  Edited for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-19.
//

import Foundation

public extension Flow {
    // MARK: - Topics & actions

    /// High-level websocket topics used by the Flow access node.
    enum WebSocketTopic: String, Codable, Sendable {
        /// Lightweight digests of new blocks.
        case blockDigests = "block_digests"
        /// Headers of new blocks.
        case blockHeaders = "block_headers"
        /// Full blocks.
        case blocks
        /// Events emitted on chain, selected by a filter.
        case events
        /// Status updates for accounts.
        case accountStatuses = "account_statuses"
        /// Status updates for a transaction.
        case transactionStatuses = "transaction_statuses"
        /// Submits a transaction and streams its status updates.
        case sendAndGetTransactionStatuses = "send_and_get_transaction_statuses"
    }

    /// Websocket action verbs.
    enum WebSocketAction: String, Codable, Sendable {
        /// Opens a subscription.
        case subscribe
        /// Closes an existing subscription.
        case unsubscribe
        /// Lists the active subscriptions on the connection.
        case listSubscriptions = "list_subscriptions"
    }

    // MARK: - Subscribe / topic responses

    /// Generic subscribe request for Flow websocket.
    struct WebSocketSubscribeRequest<Arguments: Encodable & Sendable>: Encodable, Sendable {
        /// Client-chosen subscription ID, sent on the wire as `subscription_id`.
        public let id: String?
        /// The action to perform.
        public let action: WebSocketAction
        /// The topic the action targets, or `nil` when the action does not target a topic.
        public let topic: WebSocketTopic?
        /// Topic-specific arguments, or `nil` when none are needed.
        public let arguments: Arguments?

        enum CodingKeys: String, CodingKey {
            case id = "subscription_id"
            case action
            case topic
            case arguments
        }

        /// Creates a websocket request.
        ///
        /// - Parameters:
        ///   - id: Client-chosen subscription ID.
        ///   - action: The action to perform.
        ///   - topic: The topic the action targets, if any.
        ///   - arguments: Topic-specific arguments, if any.
        public init(
            id: String?,
            action: WebSocketAction,
            topic: WebSocketTopic?,
            arguments: Arguments?
        ) {
            self.id = id
            self.action = action
            self.topic = topic
            self.arguments = arguments
        }
    }

    /// Response to a subscribe/unsubscribe/list request.
    struct WebSocketSubscribeResponse: Decodable, Sendable {
        /// The ID of the subscription the response refers to.
        public let subscriptionId: String
        /// The action this response acknowledges.
        public let action: WebSocketAction
        /// The error reported by the server, or `nil` on success.
        public let error: WebSocketSocketError?
    }

    /// Error payload from websocket.
    struct WebSocketSocketError: Codable, Sendable {
        /// The numeric error code.
        public let code: Int
        /// A human-readable error message.
        public let message: String
    }

    /// Topic response carrying typed payload `T`.
    struct WebSocketTopicResponse<T: Decodable & Sendable>: Decodable, Sendable {
        /// The ID of the subscription the message belongs to.
        public let subscriptionId: String
        /// The topic the message belongs to.
        public let topic: WebSocketTopic
        /// The decoded topic payload, or `nil` when the message carries none.
        public let payload: T?
        /// The error reported by the server, or `nil` on success.
        public let error: WebSocketSocketError?
    }

    // MARK: - Transaction status envelope

    /// Error body carried by a websocket message.
    struct WebSocketErrorBody: Decodable, Sendable {
        /// The numeric error code.
        public let code: Int
        /// A human-readable error message.
        public let message: String
    }

    /// Generic Flow websocket envelope, used for transaction status and `events` messages.
    struct WebSocketEnvelope: Decodable, Sendable {
        /// The subscription ID the message belongs to (`subscription_id` on the wire).
        public let id: String?
        /// The topic the message belongs to.
        public let topic: WebSocketTopic?
        /// The decoded transaction status payload for non-`events` topics, or `nil`.
        public let payload: TransactionStatusBody?
        /// The error reported by the server, or `nil` on success.
        public let error: WebSocketErrorBody?
        /// Decoded payload of an `events` topic message (nil for other topics).
        public let eventsPayload: WebSocketEventsPayload?
        /// Set when an `events` message arrived but its payload failed to decode.
        public let eventsDecodeError: String?

        enum CodingKeys: String, CodingKey {
            case id = "subscription_id"
            case topic
            case payload
            case error
        }

        /// Creates an envelope.
        ///
        /// - Parameters:
        ///   - id: The subscription ID.
        ///   - topic: The message topic.
        ///   - payload: The transaction status payload.
        ///   - error: The server error, if any.
        ///   - eventsPayload: The decoded `events` payload. Defaults to `nil`.
        ///   - eventsDecodeError: A description of an `events` decoding failure. Defaults to `nil`.
        public init(
            id: String?,
            topic: WebSocketTopic?,
            payload: TransactionStatusBody?,
            error: WebSocketErrorBody?,
            eventsPayload: WebSocketEventsPayload? = nil,
            eventsDecodeError: String? = nil
        ) {
            self.id = id
            self.topic = topic
            self.payload = payload
            self.error = error
            self.eventsPayload = eventsPayload
            self.eventsDecodeError = eventsDecodeError
        }

        /// Decodes an envelope.
        ///
        /// For `events` messages the payload is decoded into `eventsPayload`, and a decoding failure
        /// is recorded in `eventsDecodeError` instead of being thrown. For other topics the payload
        /// is decoded as a `TransactionStatusBody`.
        ///
        /// - Parameter decoder: The decoder to read from.
        /// - Throws: An error if `subscription_id`, `topic` or `error` is malformed, or if a
        ///   non-`events` payload cannot be decoded.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decodeIfPresent(String.self, forKey: .id)
            topic = try container.decodeIfPresent(WebSocketTopic.self, forKey: .topic)
            error = try container.decodeIfPresent(WebSocketErrorBody.self, forKey: .error)
            if topic == .events {
                payload = nil
                do {
                    eventsPayload = try container.decodeIfPresent(WebSocketEventsPayload.self, forKey: .payload)
                    eventsDecodeError = nil
                } catch {
                    eventsPayload = nil
                    eventsDecodeError = String(describing: error)
                }
            } else {
                payload = try container.decodeIfPresent(TransactionStatusBody.self, forKey: .payload)
                eventsPayload = nil
                eventsDecodeError = nil
            }
        }

        /// Convenience accessor for `payload`.
        public var transactionStatusPayload: TransactionStatusBody? {
            payload
        }
    }

    /// Transaction status payload body from websocket.
    /// Wire format nests all fields one level deeper, under
    /// `"transaction_result"`, with snake_case keys — e.g.
    /// `{ "transaction_result": { "status": "Executed", "block_id": "..." }, "message_index": 0 }`.
    struct TransactionStatusBody: Decodable, Sendable {
        /// The transaction ID (`transaction_id`), if present.
        public let txId: String?
        /// The transaction's current status.
        public let status: Flow.Transaction.Status
        /// The error message for a failed transaction, if any.
        public let errorMessage: String?
        // Websocket transaction_result.events is a flat array of individual
        // event objects, unlike the REST API's grouped Event.Result shape —
        // decode directly as [Flow.Event].
        /// The events emitted by the transaction, as a flat array.
        public let events: [Flow.Event]?
        /// The ID of the block containing the transaction, or `nil` when empty or not yet known.
        public let blockId: Flow.ID?
        /// The computation used by the transaction. Accepts a string or an integer on the wire.
        public let computationUsed: Int?

        private enum OuterCodingKeys: String, CodingKey {
            case transactionResult = "transaction_result"
        }

        private enum InnerCodingKeys: String, CodingKey {
            case txId = "transaction_id"
            case status
            case errorMessage = "error_message"
            case events
            case blockId = "block_id"
            case computationUsed = "computation_used"
        }

        /// Decodes the nested `transaction_result` object.
        ///
        /// - Parameter decoder: The decoder to read from.
        /// - Throws: An error if `transaction_result` or `status` is missing or malformed.
        public init(from decoder: Decoder) throws {
            let outer = try decoder.container(keyedBy: OuterCodingKeys.self)
            let inner = try outer.nestedContainer(keyedBy: InnerCodingKeys.self, forKey: .transactionResult)

            txId = try inner.decodeIfPresent(String.self, forKey: .txId)
            status = try inner.decode(Flow.Transaction.Status.self, forKey: .status)
            errorMessage = try inner.decodeIfPresent(String.self, forKey: .errorMessage)
            events = try inner.decodeIfPresent([Flow.Event].self, forKey: .events)

            if let blockIdHex = try inner.decodeIfPresent(String.self, forKey: .blockId), !blockIdHex.isEmpty {
                blockId = Flow.ID(hex: blockIdHex)
            } else {
                blockId = nil
            }

            if let computationString = try inner.decodeIfPresent(String.self, forKey: .computationUsed) {
                computationUsed = Int(computationString)
            } else {
                computationUsed = try inner.decodeIfPresent(Int.self, forKey: .computationUsed)
            }
        }

        /// Converts the payload into a `Flow.TransactionResult`.
        ///
        /// - Note: Missing values default instead of failing, so early statuses such as pending can be
        ///   reported. `errorMessage` defaults to an empty string, `blockId` to a 32-byte zero ID, and
        ///   computation used to `"0"`.
        ///
        /// - Returns: The equivalent transaction result.
        /// - Throws: This method is declared `throws`, but the current implementation does not throw.
        public func asTransactionResult() throws -> Flow.TransactionResult {
            let evs: [Flow.Event] = events ?? []

            let statusCode = status.rawValue // or your own mapping

            // Early-stage statuses (e.g. Pending) may not yet have a block_id,
            // error_message, or computation_used populated by the access node.
            // Default gracefully instead of throwing so callers can still see
            // the current status while waiting for later messages.
            return Flow.TransactionResult(
                status: status,
                errorMessage: errorMessage ?? "",
                events: evs,
                statusCode: statusCode,
                blockId: blockId ?? Flow.ID(data: Data(repeating: 0, count: 32)),
                computationUsed: (computationUsed ?? 0).description
            )
        }
    }
}
