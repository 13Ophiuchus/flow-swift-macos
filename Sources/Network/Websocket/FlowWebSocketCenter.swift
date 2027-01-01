//
//  FlowWebSocketCenter.swift
//  Flow
//
//  Created by Nicholas Reich on 3/22/26.
//

import Foundation
import NIOCore
import NIOHTTP1
import NIOPosix
@preconcurrency import NIOSSL
import NIOWebSocket

/// Central coordinator for WebSocket connections and subscriptions.
///
/// A single pump task reads the shared `envelopes` bus once and routes each
/// message to the subscription whose ID it carries. Concurrent iteration of
/// one `AsyncStream` would otherwise split messages between consumers.
public actor FlowWebSocketCenter {
    public static let shared = FlowWebSocketCenter()

    /// Access node limit: concurrent subscriptions per connection.
    public static let maxConcurrentSubscriptions = 20

    private let nioClient: FlowNIOWebSocketClient

    // MARK: - Shared envelope bus

    private let envelopeContinuation: AsyncStream<Flow.WebSocketEnvelope>.Continuation
    public let envelopes: AsyncStream<Flow.WebSocketEnvelope>

    // MARK: - Subscription routing

    struct Route: Sendable {
        let handle: @Sendable (Flow.WebSocketEnvelope) -> Void
        let finish: @Sendable (Error?) -> Void
    }

    private var routes: [String: Route] = [:]
    private var pumpTask: Task<Void, Never>?

    /// Designated initialiser. Pass a custom `nioClient` in tests.
    public init(nioClient: FlowNIOWebSocketClient? = nil) {
        var cont: AsyncStream<Flow.WebSocketEnvelope>.Continuation!
        envelopes = AsyncStream { cont = $0 }
        envelopeContinuation = cont

        let deliver: @Sendable (Flow.WebSocketEnvelope) -> Void = { [cont] in
            cont!.yield($0)
        }

        if let nioClient {
            self.nioClient = nioClient
        } else {
            // No accounts to preload by default. (addresses.json is a contract-name
            // map, not an account list, so it must not be loaded here.)
            self.nioClient = FlowNIOWebSocketClient(
                addresses: [],
                group: MultiThreadedEventLoopGroup(numberOfThreads: System.coreCount),
                configActor: .shared,
                onEnvelope: deliver
            )
        }
    }

    // MARK: - Public API

    /// Ensure the WebSocket connection is active.
    public func connectIfNeeded() async throws {
        try await nioClient.connectIfNeeded()
    }

    public func disconnect() async {
        pumpTask?.cancel()
        pumpTask = nil
        finishAllRoutes(error: nil)
        await nioClient.disconnect()
        envelopeContinuation.finish()
    }

    /// Number of active subscriptions on this connection (limit: 20).
    public var activeSubscriptionCount: Int { routes.count }

    /// Subscribes to the `events` topic. Each element is one block's matching
    /// events, or a heartbeat (`isHeartbeat`) with no events. Cancelling the
    /// consuming task unsubscribes. Omit both start parameters to stream live.
    ///
    /// - Note: A connection supports at most 20 active subscriptions; see
    ///   `activeSubscriptionCount`.
    ///
    /// - Parameters:
    ///   - filter: Selects the events to deliver. An event matching any entry is delivered.
    ///   - startBlockHeight: Block height to start from. Mutually exclusive with `startBlockID`.
    ///   - startBlockID: Block ID to start from. Mutually exclusive with `startBlockHeight`.
    ///   - heartbeatInterval: Heartbeat interval in blocks. Must be at least 1. Defaults to 10.
    /// - Returns: A stream with one `Flow.EventStreamBlock` per message. The stream finishes
    ///   with an error if the server rejects the subscription or an events payload cannot be
    ///   decoded.
    /// - Throws: `Flow.FError` if both start parameters are given, if `heartbeatInterval` is
    ///   below 1, or if connecting or sending the subscribe message fails.
    public func subscribeToEvents(
        filter: FlowEventFilter,
        startBlockHeight: UInt64? = nil,
        startBlockID: Flow.ID? = nil,
        heartbeatInterval: UInt64 = 10
    ) async throws -> AsyncThrowingStream<Flow.EventStreamBlock, Error> {
        guard startBlockHeight == nil || startBlockID == nil else {
            throw Flow.FError.customError(msg: "Provide either startBlockHeight or startBlockID, not both")
        }
        guard heartbeatInterval >= 1 else {
            throw Flow.FError.customError(msg: "heartbeatInterval must be at least 1 block")
        }

        let subscriptionId = "ev:" + String(
            UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(8)
        )
        let (stream, continuation) = AsyncThrowingStream<Flow.EventStreamBlock, Error>.makeStream()

        try addRoute(
            id: subscriptionId,
            handle: { envelope in
                if let error = envelope.error {
                    continuation.finish(throwing: Flow.FError.customError(
                        msg: "Server rejected events subscription \(subscriptionId): [\(error.code)] \(error.message)"
                    ))
                    return
                }
                guard envelope.topic == .events else { return }
                if let decodeError = envelope.eventsDecodeError {
                    continuation.finish(throwing: Flow.FError.customError(
                        msg: "Could not decode events payload for \(subscriptionId): \(decodeError)"
                    ))
                    return
                }
                guard let payload = envelope.eventsPayload else { return }
                continuation.yield(Flow.EventStreamBlock(payload))
            },
            finish: { error in continuation.finish(throwing: error) }
        )
        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            _Concurrency.Task { await self.releaseRoute(subscriptionId) }
        }

        do {
            try await nioClient.connectIfNeeded()
            startPumpIfNeeded()
            try await nioClient.sendSubscribeMessage(
                subscriptionId: subscriptionId,
                topic: .events,
                arguments: filter.arguments(
                    startBlockHeight: startBlockHeight,
                    startBlockID: startBlockID?.hex,
                    heartbeatInterval: heartbeatInterval
                )
            )
        } catch {
            routes.removeValue(forKey: subscriptionId)
            continuation.finish(throwing: error)
            throw error
        }
        return stream
    }

    /// Send a subscribe frame and return an `AsyncThrowingStream` of decoded
    /// `TransactionStatusBody` payloads for the given transaction ID.
    public func subscribeToTransactionStatus(
        id: Flow.ID
    ) async throws -> AsyncThrowingStream<Flow.TopicResponse<Flow.TransactionStatusBody>, Error> {
        let subscriptionId = "tx:\(id.hex.prefix(16))"
        let (stream, continuation) = AsyncThrowingStream<
            Flow.TopicResponse<Flow.TransactionStatusBody>, Error
        >.makeStream()

        try addRoute(
            id: subscriptionId,
            handle: { envelope in
                if let error = envelope.error {
                    continuation.finish(throwing: Flow.FError.customError(
                        msg: "Server rejected subscription \(subscriptionId): [\(error.code)] \(error.message)"
                    ))
                    return
                }
                guard
                    envelope.topic == .transactionStatuses,
                    let payload = envelope.transactionStatusPayload
                else { return }
                continuation.yield(
                    Flow.TopicResponse(subscriptionId: envelope.id ?? subscriptionId, payload: payload)
                )
            },
            finish: { error in continuation.finish(throwing: error) }
        )
        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            _Concurrency.Task { await self.releaseRoute(subscriptionId) }
        }

        do {
            try await nioClient.connectIfNeeded()
            startPumpIfNeeded()
            try await nioClient.sendTransactionStatusSubscribe(id: id)
        } catch {
            routes.removeValue(forKey: subscriptionId)
            continuation.finish(throwing: error)
            throw error
        }
        return stream
    }

    // MARK: - Routing internals

    func addRoute(
        id: String,
        handle: @escaping @Sendable (Flow.WebSocketEnvelope) -> Void,
        finish: @escaping @Sendable (Error?) -> Void
    ) throws {
        guard routes[id] == nil else {
            throw Flow.FError.customError(msg: "Already subscribed with id \(id)")
        }
        guard routes.count < Self.maxConcurrentSubscriptions else {
            throw Flow.FError.customError(
                msg: "Subscription limit reached (\(Self.maxConcurrentSubscriptions) per connection)"
            )
        }
        routes[id] = Route(handle: handle, finish: finish)
    }

    func route(_ envelope: Flow.WebSocketEnvelope) {
        guard let id = envelope.id, let route = routes[id] else { return }
        route.handle(envelope)
    }

    private func releaseRoute(_ id: String) async {
        guard routes.removeValue(forKey: id) != nil else { return }
        try? await nioClient.sendUnsubscribe(subscriptionId: id)
    }

    private func finishAllRoutes(error: Error?) {
        let all = routes
        routes.removeAll()
        for route in all.values { route.finish(error) }
    }

    private func startPumpIfNeeded() {
        guard pumpTask == nil else { return }
        let stream = envelopes
        pumpTask = _Concurrency.Task { [weak self] in
            for await envelope in stream {
                guard let self else { return }
                await self.route(envelope)
            }
            await self?.finishAllRoutes(error: nil)
        }
    }
}
