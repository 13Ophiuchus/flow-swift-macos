import Foundation

let url = URL(string: "wss://rest-testnet.onflow.org/v1/ws")!
let task = URLSession.shared.webSocketTask(with: url)
task.resume()

func send(_ obj: [String: Any]) async throws {
    let data = try JSONSerialization.data(withJSONObject: obj)
    try await task.send(.string(String(decoding: data, as: UTF8.self)))
}
func recv() async throws -> String {
    switch try await task.receive() {
    case .string(let s): return s
    case .data(let d): return String(decoding: d, as: UTF8.self)
    @unknown default: return ""
    }
}

try await send(["subscription_id": "probe-1", "action": "subscribe", "topic": "block_digests", "arguments": ["block_status": "finalized"]])
var dataFrames = 0
while dataFrames < 3 {
    let m = try await recv()
    print(String(m.prefix(300)))
    if m.contains("\"payload\"") { dataFrames += 1 }
}
try await send(["subscription_id": "probe-1", "action": "unsubscribe"])
print("after unsubscribe:", String(try await recv().prefix(200)))
task.cancel(with: .normalClosure, reason: nil)
