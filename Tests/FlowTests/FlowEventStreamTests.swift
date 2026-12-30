//
//  FlowEventStreamTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

@Suite("FlowEventFilter")
struct FlowEventFilterTests {
    @Test("Builds and normalizes event types")
    func eventType() throws {
        let type = try FlowEventFilter.eventType(
            address: "0x7E60DF042A9C0868", contract: "FlowToken", event: "TokensWithdrawn"
        )
        #expect(type == "A.7e60df042a9c0868.FlowToken.TokensWithdrawn")
        let filter = try FlowEventFilter(
            eventTypes: [type, type, "flow.AccountCreated"],
            addresses: ["0x7e60df042a9c0868"],
            contracts: ["A.7e60df042a9c0868.FlowToken"]
        )
        #expect(filter.eventTypes.count == 2)
        #expect(filter.addresses == ["7e60df042a9c0868"])
    }

    @Test("Rejects invalid filters", arguments: [
        ([String](), [String](), [String]()),
        (["FlowToken.TokensWithdrawn"], [], []),
        (["A.1234.FlowToken.TokensWithdrawn"], [], []),
        ([], ["0x1234"], []),
        ([], [], ["A.7e60df042a9c0868"]),
        (["A.7e60df042a9c0868.Flow Token.X"], [], []),
    ])
    func invalid(types: [String], addresses: [String], contracts: [String]) {
        #expect(throws: (any Error).self) {
            try FlowEventFilter(eventTypes: types, addresses: addresses, contracts: contracts)
        }
    }

    @Test("Encodes WebSocket argument names")
    func arguments() throws {
        let filter = try FlowEventFilter(
            eventTypes: ["A.7e60df042a9c0868.FlowToken.TokensWithdrawn", "flow.AccountCreated"]
        )
        let args = filter.arguments(startBlockHeight: 123, startBlockID: nil, heartbeatInterval: 10)
        let data = try JSONEncoder().encode(args)
        let dict = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(dict["event_types"] as? [String] == [
            "A.7e60df042a9c0868.FlowToken.TokensWithdrawn", "flow.AccountCreated",
        ])
        #expect(dict["start_block_height"] as? String == "123")
        #expect(dict["heartbeat_interval"] as? String == "10")
        #expect(dict["addresses"] == nil)
        #expect(dict["contracts"] == nil)
    }
}

@Suite("WebSocketEnvelope topics")
struct WebSocketEnvelopeTopicTests {
    private func decode(_ json: String) throws -> Flow.WebSocketEnvelope {
        try JSONDecoder().decode(Flow.WebSocketEnvelope.self, from: Data(json.utf8))
    }

    @Test("Decodes an events heartbeat")
    func heartbeat() throws {
        let envelope = try decode("""
        {"subscription_id":"ev:abcd1234","topic":"events","payload":
        {"block_id":"aa","block_height":"100","block_timestamp":"2026-12-30T00:00:00Z","events":[],"message_index":"0"}}
        """)
        let payload = try #require(envelope.eventsPayload)
        #expect(payload.blockHeight == 100)
        #expect(payload.messageIndex == 0)
        #expect(envelope.payload == nil)
        #expect(Flow.EventStreamBlock(payload).isHeartbeat)
    }

    @Test("Malformed events payload is reported, not thrown")
    func malformed() throws {
        let envelope = try decode(#"{"subscription_id":"ev:x","topic":"events","payload":"nope"}"#)
        #expect(envelope.eventsPayload == nil)
        #expect(envelope.eventsDecodeError != nil)
    }

    @Test("Transaction status payloads still decode")
    func transactionStatus() throws {
        let envelope = try decode("""
        {"subscription_id":"tx:abc","topic":"transaction_statuses","payload":
        {"transaction_result":{"status":"Executed"}}}
        """)
        #expect(envelope.transactionStatusPayload != nil)
        #expect(envelope.eventsPayload == nil)
    }

    @Test("Error envelopes decode")
    func error() throws {
        let envelope = try decode(#"{"subscription_id":"ev:x","error":{"code":400,"message":"bad"}}"#)
        #expect(envelope.error?.code == 400)
    }
}

@Suite("FlowWebSocketCenter routing")
struct FlowWebSocketCenterRoutingTests {
    private func envelope(_ id: String) throws -> Flow.WebSocketEnvelope {
        try JSONDecoder().decode(
            Flow.WebSocketEnvelope.self, from: Data(#"{"subscription_id":"\#(id)"}"#.utf8)
        )
    }

    @Test("Routes each message to its own subscription only")
    func fanOut() async throws {
        let center = FlowWebSocketCenter()
        let (streamA, contA) = AsyncStream<String>.makeStream()
        let (streamB, contB) = AsyncStream<String>.makeStream()
        try await center.addRoute(id: "a", handle: { contA.yield($0.id ?? "") }, finish: { _ in contA.finish() })
        try await center.addRoute(id: "b", handle: { contB.yield($0.id ?? "") }, finish: { _ in contB.finish() })

        for id in ["a", "b", "a", "zzz"] { await center.route(try envelope(id)) }
        await center.disconnect()

        var gotA: [String] = []
        for await value in streamA { gotA.append(value) }
        var gotB: [String] = []
        for await value in streamB { gotB.append(value) }
        #expect(gotA == ["a", "a"])
        #expect(gotB == ["b"])
    }

    @Test("Rejects duplicate IDs and enforces the 20-subscription limit")
    func limits() async throws {
        let center = FlowWebSocketCenter()
        for index in 0 ..< FlowWebSocketCenter.maxConcurrentSubscriptions {
            try await center.addRoute(id: "s\(index)", handle: { _ in }, finish: { _ in })
        }
        #expect(await center.activeSubscriptionCount == 20)
        await #expect(throws: (any Error).self) {
            try await center.addRoute(id: "s0", handle: { _ in }, finish: { _ in })
        }
        await #expect(throws: (any Error).self) {
            try await center.addRoute(id: "extra", handle: { _ in }, finish: { _ in })
        }
        await center.disconnect()
    }
}
