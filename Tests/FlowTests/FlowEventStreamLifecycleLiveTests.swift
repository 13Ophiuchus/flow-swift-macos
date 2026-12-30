//
//  FlowEventStreamLifecycleLiveTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

private let depositedType = "A.1654653399040a61.FlowToken.TokensDeposited"

private func firstBlock(
    _ stream: AsyncThrowingStream<Flow.EventStreamBlock, Error>
) async throws -> Flow.EventStreamBlock? {
    for try await block in stream { return block }
    return nil
}

private func waitUntil(_ condition: () async -> Bool) async -> Bool {
    for _ in 0 ..< 30 {
        if await condition() { return true }
        try? await _Concurrency.Task.sleep(nanoseconds: 100_000_000)
    }
    return await condition()
}

/// Network tests against mainnet. Run with `FLOW_WS_LIVE=1`.
@Suite("Live events lifecycle", .enabled(if: ProcessInfo.processInfo.environment["FLOW_WS_LIVE"] == "1"))
struct FlowEventStreamLifecycleLiveTests {
    @Test("start_block_height replays from an earlier block", .timeLimit(.minutes(1)))
    func startHeight() async throws {
        let center = FlowWebSocketCenter()
        let filter = try FlowEventFilter(eventTypes: [depositedType])

        let live = try await center.subscribeToEvents(filter: filter, heartbeatInterval: 1)
        let liveBlock = try #require(try await firstBlock(live))
        let head = try #require(liveBlock.blockHeight)
        print("LIVE head=\(head)")

        let start = head - 30
        let replay = try await center.subscribeToEvents(
            filter: filter, startBlockHeight: start, heartbeatInterval: 1
        )
        let first = try #require(try await firstBlock(replay))
        let height = try #require(first.blockHeight)
        print("LIVE replay start=\(start) firstHeight=\(height)")

        #expect(height >= start)
        #expect(height < head)
        await center.disconnect()
    }

    @Test("Cancelling the consumer unsubscribes and frees the slot", .timeLimit(.minutes(1)))
    func unsubscribe() async throws {
        let center = FlowWebSocketCenter()
        let filter = try FlowEventFilter(eventTypes: [depositedType])

        let stream = try await center.subscribeToEvents(filter: filter, heartbeatInterval: 1)
        #expect(await center.activeSubscriptionCount == 1)

        let consumer = _Concurrency.Task { () -> Int in
            var count = 0
            do { for try await _ in stream { count += 1 } } catch {}
            return count
        }
        try await _Concurrency.Task.sleep(nanoseconds: 3_000_000_000)
        consumer.cancel()
        let received = await consumer.value
        print("LIVE consumer received \(received) messages before cancel")
        #expect(received > 0)

        let freed = await waitUntil { await center.activeSubscriptionCount == 0 }
        #expect(freed)

        try await _Concurrency.Task.sleep(nanoseconds: 1_500_000_000)

        let again = try await center.subscribeToEvents(filter: filter, heartbeatInterval: 1)
        let block = try await firstBlock(again)
        print("LIVE resubscribe on same socket received message: \(block != nil)")
        #expect(block != nil)
        await center.disconnect()
    }
}
