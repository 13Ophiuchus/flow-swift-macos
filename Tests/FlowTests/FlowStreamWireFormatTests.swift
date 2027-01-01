import Foundation
import Testing

private struct WireError: Decodable, Equatable {
    let code: Int
    let message: String
}

private struct WireFrame: Decodable {
    enum Kind: Equatable { case ack, data, error }
    let subscriptionID: String?
    let action: String?
    let topic: String?
    let error: WireError?
    let hasPayload: Bool

    private enum CodingKeys: String, CodingKey {
        case subscriptionID = "subscription_id", action, topic, payload, error
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subscriptionID = try c.decodeIfPresent(String.self, forKey: .subscriptionID)
        action = try c.decodeIfPresent(String.self, forKey: .action)
        topic = try c.decodeIfPresent(String.self, forKey: .topic)
        error = try c.decodeIfPresent(WireError.self, forKey: .error)
        hasPayload = c.contains(.payload)
    }

    var kind: Kind {
        if error != nil { return .error }
        if hasPayload { return .data }
        return .ack
    }
}

private enum Fixture {
    static let ack = #"{"subscription_id":"some-id-1","action":"subscribe"}"#
    static let unsubscribeAck = #"{"subscription_id":"some-id-1","action":"unsubscribe"}"#
    static let data = #"{"subscription_id":"some-id-1","topic":"block_digests","payload":{"id":"0x1234","height":"123456789","timestamp":"2025-01-02T10:00:00Z"}}"#
    static let error = #"{"subscription_id":"some-id-1","error":{"code":400,"message":"invalid message"}}"#
}

@Suite("Flow WebSocket stream wire format")
struct FlowStreamWireFormatTests {
    private func decode(_ s: String) throws -> WireFrame {
        try JSONDecoder().decode(WireFrame.self, from: Data(s.utf8))
    }

    @Test func classifiesAck() throws {
        let f = try decode(Fixture.ack)
        #expect(f.kind == .ack)
        #expect(f.action == "subscribe")
        #expect(f.subscriptionID == "some-id-1")
    }

    @Test func classifiesUnsubscribeAck() throws {
        let f = try decode(Fixture.unsubscribeAck)
        #expect(f.kind == .ack)
        #expect(f.action == "unsubscribe")
    }

    @Test func classifiesDataFrame() throws {
        let f = try decode(Fixture.data)
        #expect(f.kind == .data)
        #expect(f.topic == "block_digests")
    }

    @Test func classifiesErrorFrame() throws {
        let f = try decode(Fixture.error)
        #expect(f.kind == .error)
        #expect(f.error == WireError(code: 400, message: "invalid message"))
    }
}

@Suite("Flow WebSocket live round trip",
       .enabled(if: ProcessInfo.processInfo.environment["FLOW_WS_LIVE"] != nil))
struct FlowStreamLiveTests {
    private static let endpoint = URL(string: "wss://rest-testnet.onflow.org/v1/ws")!

    private func receive(_ task: URLSessionWebSocketTask, seconds: UInt64 = 30) async throws -> String {
        try await withThrowingTaskGroup(of: String.self) { group in
            group.addTask {
                switch try await task.receive() {
                case .string(let s): return s
                case .data(let d): return String(decoding: d, as: UTF8.self)
                @unknown default: return ""
                }
            }
            group.addTask {
                try await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                throw URLError(.timedOut)
            }
            let first = try await group.next()!
            group.cancelAll()
            return first
        }
    }

    private func send(_ task: URLSessionWebSocketTask, _ json: String) async throws {
        try await task.send(.string(json))
    }

    private func decode(_ s: String) throws -> WireFrame {
        try JSONDecoder().decode(WireFrame.self, from: Data(s.utf8))
    }

    @Test func subscribeReceiveUnsubscribe() async throws {
        let task = URLSession.shared.webSocketTask(with: Self.endpoint)
        task.resume()
        defer { task.cancel(with: .normalClosure, reason: nil) }

        try await send(task, #"{"subscription_id":"it-1","action":"subscribe","topic":"block_digests","arguments":{"block_status":"finalized"}}"#)

        var sawAck = false
        var dataFrames = 0
        while dataFrames < 2 {
            let f = try decode(try await receive(task))
            #expect(f.subscriptionID == "it-1")
            switch f.kind {
            case .ack: sawAck = true
            case .data:
                #expect(f.topic == "block_digests")
                dataFrames += 1
            case .error:
                Issue.record("unexpected error frame: \(String(describing: f.error))")
                return
            }
        }
        #expect(sawAck)

        try await send(task, #"{"subscription_id":"it-1","action":"unsubscribe"}"#)
        var gotUnsubscribe = false
        for _ in 0..<20 where !gotUnsubscribe {
            let f = try decode(try await receive(task))
            if f.kind == .ack, f.action == "unsubscribe" { gotUnsubscribe = true }
        }
        #expect(gotUnsubscribe)
    }

    @Test func invalidTopicYieldsErrorFrame() async throws {
        let task = URLSession.shared.webSocketTask(with: Self.endpoint)
        task.resume()
        defer { task.cancel(with: .normalClosure, reason: nil) }

        try await send(task, #"{"subscription_id":"it-2","action":"subscribe","topic":"nonexistent_topic"}"#)
        let f = try decode(try await receive(task))
        #expect(f.kind == .error)
    }
}
