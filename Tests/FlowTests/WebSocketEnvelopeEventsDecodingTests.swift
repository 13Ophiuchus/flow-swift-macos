import Foundation
import Testing
@testable import Flow

@Suite("WebSocket envelope events decoding")
struct WebSocketEnvelopeEventsDecodingTests {
    private static let capturedFrame = #"""
    {"subscription_id":"ev:156944fd","topic":"events","payload":{"block_id":"0375337edf4b79774de8ace875c256605dd68f945402f922260f4481530e5df3","block_height":"176225669","block_timestamp":"2027-01-01T01:26:50.247Z","events":[{"type":"A.1654653399040a61.FlowToken.TokensDeposited","transaction_id":"2e96bf8b7b7f3b1e8bffa98f43eaf2fb1c02aaeb24df7f56700200aafd403e6c","transaction_index":"0","event_index":"4","payload":"eyJ2YWx1ZSI6eyJpZCI6IkEuMTY1NDY1MzM5OTA0MGE2MS5GbG93VG9rZW4uVG9rZW5zRGVwb3NpdGVkIiwiZmllbGRzIjpbeyJ2YWx1ZSI6eyJ2YWx1ZSI6IjAuMDA2NzAwMDAiLCJ0eXBlIjoiVUZpeDY0In0sIm5hbWUiOiJhbW91bnQifSx7InZhbHVlIjp7InZhbHVlIjp7InZhbHVlIjoiMHhmOTE5ZWU3NzQ0N2I3NDk3IiwidHlwZSI6IkFkZHJlc3MifSwidHlwZSI6Ik9wdGlvbmFsIn0sIm5hbWUiOiJ0byJ9XX0sInR5cGUiOiJFdmVudCJ9Cg=="}],"message_index":0}}
    """#

    private static let malformedEvents =
        #"{"subscription_id":"ev:bad","topic":"events","payload":"not-an-object"}"#

    private static let subscribeAck =
        #"{"subscription_id":"ev:156944fd","action":"subscribe"}"#

    private func decode(_ s: String) throws -> Flow.WebSocketEnvelope {
        try JSONDecoder().decode(Flow.WebSocketEnvelope.self, from: Data(s.utf8))
    }

    @Test func capturedEventsFrameDecodes() throws {
        let e = try decode(Self.capturedFrame)
        #expect(e.id == "ev:156944fd")
        #expect(e.topic == .events)
        #expect(e.payload == nil)
        #expect(e.eventsPayload != nil)
        #expect(e.eventsDecodeError == nil)
    }

    @Test func malformedEventsPayloadRecordsDecodeError() throws {
        let e = try decode(Self.malformedEvents)
        #expect(e.topic == .events)
        #expect(e.eventsPayload == nil)
        #expect(e.eventsDecodeError != nil)
    }

    @Test func subscribeAckHasNoTopicOrPayload() throws {
        let e = try decode(Self.subscribeAck)
        #expect(e.topic == nil)
        #expect(e.payload == nil)
        #expect(e.eventsPayload == nil)
        #expect(e.eventsDecodeError == nil)
    }
}
