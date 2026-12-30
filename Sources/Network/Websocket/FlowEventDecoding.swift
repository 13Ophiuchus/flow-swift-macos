//
//  FlowEventDecoding.swift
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
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation

public extension Flow {
    /// An on-chain event decoded into a Swift value, with its block context.
    struct DecodedEvent<Value: Decodable & Sendable>: Sendable {
        public let value: Value
        public let type: String
        public let transactionId: Flow.ID
        public let transactionIndex: Int
        public let eventIndex: Int
        public let blockId: String?
        public let blockHeight: UInt64?
    }
}

public extension Flow.Event {
    /// Event payload as a `CadenceValue` (nil if the payload is not JSON-Cadence).
    var cadenceValue: CadenceValue? {
        payload.fields.map { CadenceValue($0) }
    }
}

public extension Flow.EventStreamBlock {
    /// Decodes every event of `eventType` in this block into `Value`.
    /// Throws if a matching event does not fit `Value`.
    func decodedEvents<Value: Decodable & Sendable>(
        _ type: Value.Type,
        ofType eventType: String
    ) throws -> [Flow.DecodedEvent<Value>] {
        try events(ofType: eventType).map { event in
            Flow.DecodedEvent(
                value: try event.payload.decode(type),
                type: event.type,
                transactionId: event.transactionId,
                transactionIndex: event.transactionIndex,
                eventIndex: event.eventIndex,
                blockId: blockId,
                blockHeight: blockHeight
            )
        }
    }
}

public extension AsyncThrowingStream where Element == Flow.EventStreamBlock, Failure == Error {
    /// Flattens block messages into decoded events of one type. Heartbeats and
    /// non-matching events are skipped. Cancelling the result cancels the
    /// source, which unsubscribes.
    func decoded<Value: Decodable & Sendable>(
        _ type: Value.Type,
        ofType eventType: String
    ) -> AsyncThrowingStream<Flow.DecodedEvent<Value>, Error> {
        let source = self
        return AsyncThrowingStream<Flow.DecodedEvent<Value>, Error> { continuation in
            let task = _Concurrency.Task {
                do {
                    for try await block in source {
                        for item in try block.decodedEvents(type, ofType: eventType) {
                            continuation.yield(item)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
