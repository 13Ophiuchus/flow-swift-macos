//
//  FlowEventDecodingTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

private struct Deposited: Decodable, Sendable, Equatable {
    let amount: Decimal
}

private let depositedType = "A.1654653399040a61.FlowToken.TokensDeposited"

private func makeEvent(type: String, amount: String, index: Int) throws -> Flow.Event {
    let cdc = """
    {"type":"Event","value":{"id":"\(type)","fields":[
    {"name":"amount","value":{"type":"UFix64","value":"\(amount)"}},
    {"name":"to","value":{"type":"Optional","value":null}}]}}
    """
    let json = """
    {"type":"\(type)","transaction_id":"\(String(repeating: "ab", count: 32))",
    "transaction_index":"0","event_index":"\(index)",
    "payload":"\(Data(cdc.utf8).base64EncodedString())"}
    """
    return try JSONDecoder().decode(Flow.Event.self, from: Data(json.utf8))
}

private func makeBlock(_ events: [Flow.Event]) -> Flow.EventStreamBlock {
    Flow.EventStreamBlock(
        Flow.WebSocketEventsPayload(
            blockId: "aa", blockHeight: 7, blockTimestamp: nil, events: events, messageIndex: 0
        )
    )
}

@Suite("Typed event decoding")
struct FlowEventDecodingTests {
    @Test("Decodes matching events with block context")
    func decodes() throws {
        let block = makeBlock([
            try makeEvent(type: depositedType, amount: "1.50000000", index: 0),
            try makeEvent(type: "A.1654653399040a61.FlowToken.TokensWithdrawn", amount: "9.00000000", index: 1),
        ])
        let decoded = try block.decodedEvents(Deposited.self, ofType: depositedType)
        #expect(decoded.count == 1)
        #expect(decoded[0].value.amount == Decimal(string: "1.5"))
        #expect(decoded[0].blockHeight == 7)
        #expect(decoded[0].eventIndex == 0)
    }

    @Test("Exposes the payload as a CadenceValue")
    func cadenceValue() throws {
        let event = try makeEvent(type: depositedType, amount: "2.00000000", index: 0)
        let value = try #require(event.cadenceValue)
        #expect(value[field: "amount"]?.asDecimal == Decimal(string: "2"))
    }

    @Test("Throws when the payload does not fit the target type")
    func mismatch() throws {
        struct Wrong: Decodable, Sendable { let missing: String }
        let block = makeBlock([try makeEvent(type: depositedType, amount: "1.00000000", index: 0)])
        #expect(throws: (any Error).self) {
            try block.decodedEvents(Wrong.self, ofType: depositedType)
        }
    }

    @Test("Stream adapter skips heartbeats and flattens events")
    func streamAdapter() async throws {
        let (source, continuation) = AsyncThrowingStream<Flow.EventStreamBlock, Error>.makeStream()
        continuation.yield(makeBlock([]))
        continuation.yield(makeBlock([
            try makeEvent(type: depositedType, amount: "3.00000000", index: 0),
            try makeEvent(type: depositedType, amount: "4.00000000", index: 1),
        ]))
        continuation.finish()

        var amounts: [Decimal] = []
        for try await item in source.decoded(Deposited.self, ofType: depositedType) {
            amounts.append(item.value.amount)
        }
        #expect(amounts == [Decimal(string: "3")!, Decimal(string: "4")!])
    }
}

/// Network smoke test against mainnet. Run with `FLOW_WS_LIVE=1`.
@Suite("Live events stream", .enabled(if: ProcessInfo.processInfo.environment["FLOW_WS_LIVE"] == "1"))
struct FlowEventStreamLiveTests {
    @Test("Receives and decodes FlowToken deposits", .timeLimit(.minutes(1)))
    func live() async throws {
        let center = FlowWebSocketCenter()
        let filter = try FlowEventFilter(eventTypes: [depositedType])
        let stream = try await center.subscribeToEvents(filter: filter, heartbeatInterval: 5)

        var messages = 0
        var decodedAny = false
        for try await block in stream {
            messages += 1
            print("LIVE message \(messages): height=\(String(describing: block.blockHeight)) events=\(block.events.count) heartbeat=\(block.isHeartbeat)")
            if !block.isHeartbeat {
                let decoded = try block.decodedEvents(Deposited.self, ofType: depositedType)
                decodedAny = !decoded.isEmpty
                break
            }
            if messages >= 30 { break }
        }
        await center.disconnect()
        #expect(messages > 0)
        #expect(decodedAny)
    }
}
