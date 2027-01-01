//
//  FlowEventStream.swift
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

/// Filter for the WebSocket `events` topic. Any event matching at least one
/// entry is delivered. Addresses are stored without `0x`, as the node expects.
public struct FlowEventFilter: Sendable, Equatable {
    /// Fully qualified event types to match, such as `A.<address>.<Contract>.<Event>` or `flow.<Event>`.
    public let eventTypes: [String]
    /// Account addresses to match, stored as 16 lowercase hex characters without the `0x` prefix.
    public let addresses: [String]
    /// Fully qualified contract identifiers to match, in the form `A.<address>.<Contract>`.
    public let contracts: [String]

    /// Creates a filter after validating and normalizing every value.
    ///
    /// Addresses are lowercased and stripped of `0x`, and duplicates are removed.
    ///
    /// - Parameters:
    ///   - eventTypes: Event types to match, such as `A.<address>.<Contract>.<Event>` or `flow.<Event>`.
    ///   - addresses: Account addresses to match, with or without the `0x` prefix.
    ///   - contracts: Contract identifiers to match, in the form `A.<address>.<Contract>`.
    /// - Throws: `Flow.FError` if any value is malformed, or if all three lists are empty.
    public init(
        eventTypes: [String] = [],
        addresses: [String] = [],
        contracts: [String] = []
    ) throws {
        let types = try eventTypes.map(Self.normalizedEventType)
        let addrs = try addresses.map(Self.normalizedAddress)
        let conts = try contracts.map(Self.normalizedContract)
        guard !(types.isEmpty && addrs.isEmpty && conts.isEmpty) else {
            throw Flow.FError.customError(msg: "Event filter needs at least one event type, address or contract")
        }
        self.eventTypes = Self.unique(types)
        self.addresses = Self.unique(addrs)
        self.contracts = Self.unique(conts)
    }

    /// Builds `A.<address>.<Contract>.<Event>`.
    public static func eventType(address: String, contract: String, event: String) throws -> String {
        try normalizedEventType("A.\(try normalizedAddress(address)).\(contract).\(event)")
    }

    func arguments(
        startBlockHeight: UInt64?,
        startBlockID: String?,
        heartbeatInterval: UInt64?
    ) -> Flow.WebSocketEventsArguments {
        Flow.WebSocketEventsArguments(
            eventTypes: eventTypes.isEmpty ? nil : eventTypes,
            addresses: addresses.isEmpty ? nil : addresses,
            contracts: contracts.isEmpty ? nil : contracts,
            startBlockHeight: startBlockHeight.map(String.init),
            startBlockId: startBlockID,
            heartbeatInterval: heartbeatInterval.map(String.init)
        )
    }

    // MARK: - Validation

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }

    private static func isIdentifier(_ value: Substring) -> Bool {
        guard let first = value.first, first.isLetter || first == "_" else { return false }
        return value.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    static func normalizedAddress(_ raw: String) throws -> String {
        var value = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if value.hasPrefix("0x") { value.removeFirst(2) }
        guard value.count == 16, value.allSatisfy({ $0.isHexDigit }) else {
            throw Flow.FError.customError(msg: "Invalid Flow address '\(raw)'")
        }
        return value
    }

    static func normalizedEventType(_ raw: String) throws -> String {
        let parts = raw.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        if parts.count == 2, parts[0] == "flow", isIdentifier(parts[1]) {
            return "flow.\(parts[1])"
        }
        guard parts.count == 4, parts[0] == "A", isIdentifier(parts[2]), isIdentifier(parts[3]) else {
            throw Flow.FError.customError(msg: "Invalid event type '\(raw)' (expected A.<address>.<Contract>.<Event> or flow.<Event>)")
        }
        return "A.\(try normalizedAddress(String(parts[1]))).\(parts[2]).\(parts[3])"
    }

    static func normalizedContract(_ raw: String) throws -> String {
        let parts = raw.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "A", isIdentifier(parts[2]) else {
            throw Flow.FError.customError(msg: "Invalid contract identifier '\(raw)' (expected A.<address>.<Contract>)")
        }
        return "A.\(try normalizedAddress(String(parts[1]))).\(parts[2])"
    }
}

public extension Flow {
    /// Arguments of an `events` subscription (WebSocket field names).
    struct WebSocketEventsArguments: Encodable, Sendable, Equatable {
        /// Fully qualified event types to match, such as `A.<address>.<Contract>.<Event>` or `flow.<Event>`.
        public let eventTypes: [String]?
        /// Account addresses to match, as 16 lowercase hex characters without the `0x` prefix.
        public let addresses: [String]?
        /// Fully qualified contract identifiers to match, in the form `A.<address>.<Contract>`.
        public let contracts: [String]?
        /// Block height to start streaming from, encoded as a decimal string.
        public let startBlockHeight: String?
        /// Block ID to start streaming from, as a hex string.
        public let startBlockId: String?
        /// Heartbeat interval in blocks, encoded as a decimal string.
        public let heartbeatInterval: String?

        private enum CodingKeys: String, CodingKey {
            case eventTypes = "event_types"
            case addresses
            case contracts
            case startBlockHeight = "start_block_height"
            case startBlockId = "start_block_id"
            case heartbeatInterval = "heartbeat_interval"
        }

        /// Creates subscription arguments. Parameters left as `nil` are omitted from the encoded request.
        ///
        /// - Parameters:
        ///   - eventTypes: Event types to match.
        ///   - addresses: Account addresses to match.
        ///   - contracts: Contract identifiers to match.
        ///   - startBlockHeight: Block height to start from, as a decimal string.
        ///   - startBlockId: Block ID to start from, as a hex string.
        ///   - heartbeatInterval: Heartbeat interval in blocks, as a decimal string.
        public init(
            eventTypes: [String]? = nil,
            addresses: [String]? = nil,
            contracts: [String]? = nil,
            startBlockHeight: String? = nil,
            startBlockId: String? = nil,
            heartbeatInterval: String? = nil
        ) {
            self.eventTypes = eventTypes
            self.addresses = addresses
            self.contracts = contracts
            self.startBlockHeight = startBlockHeight
            self.startBlockId = startBlockId
            self.heartbeatInterval = heartbeatInterval
        }
    }

    /// Wire payload of an `events` topic message: one block's matching events,
    /// or an empty list for a heartbeat.
    struct WebSocketEventsPayload: Decodable, Sendable {
        /// ID of the block that produced these events, as a hex string.
        public let blockId: String?
        /// Height of the block that produced these events.
        public let blockHeight: UInt64?
        /// Timestamp of the block, as an ISO 8601 string.
        public let blockTimestamp: String?
        /// Events that matched the subscription in this block. Empty for a heartbeat.
        public let events: [Flow.Event]
        /// Sequence number of this message within the subscription.
        public let messageIndex: UInt64?

        private enum CodingKeys: String, CodingKey {
            case blockId = "block_id"
            case blockHeight = "block_height"
            case blockTimestamp = "block_timestamp"
            case events
            case messageIndex = "message_index"
        }

        /// Creates a payload from already decoded values.
        ///
        /// - Parameters:
        ///   - blockId: ID of the block that produced the events.
        ///   - blockHeight: Height of that block.
        ///   - blockTimestamp: Timestamp of that block.
        ///   - events: Events that matched the subscription.
        ///   - messageIndex: Sequence number of this message.
        public init(
            blockId: String?, blockHeight: UInt64?, blockTimestamp: String?,
            events: [Flow.Event], messageIndex: UInt64?
        ) {
            self.blockId = blockId
            self.blockHeight = blockHeight
            self.blockTimestamp = blockTimestamp
            self.events = events
            self.messageIndex = messageIndex
        }

        private static func flexibleUInt(
            _ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys
        ) -> UInt64? {
            if let text = try? container.decodeIfPresent(String.self, forKey: key), let value = UInt64(text) {
                return value
            }
            if let value = try? container.decodeIfPresent(UInt64.self, forKey: key) { return value }
            return nil
        }

        /// Decodes a payload from the WebSocket wire format.
        ///
        /// Heights and indexes may arrive as strings or numbers, and a missing `events` list decodes as empty.
        ///
        /// - Parameter decoder: The decoder to read from.
        /// - Throws: A decoding error if `block_id`, `block_timestamp` or `events` has the wrong type.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            blockId = try container.decodeIfPresent(String.self, forKey: .blockId)
            blockHeight = Self.flexibleUInt(container, .blockHeight)
            blockTimestamp = try container.decodeIfPresent(String.self, forKey: .blockTimestamp)
            events = try container.decodeIfPresent([Flow.Event].self, forKey: .events) ?? []
            messageIndex = Self.flexibleUInt(container, .messageIndex)
        }
    }

    /// One message of an event subscription.
    struct EventStreamBlock: Sendable {
        /// ID of the block that produced these events, as a hex string.
        public let blockId: String?
        /// Height of the block that produced these events.
        public let blockHeight: UInt64?
        /// Timestamp of the block, as an ISO 8601 string.
        public let blockTimestamp: String?
        /// Sequence number of this message within the subscription.
        public let messageIndex: UInt64?
        /// Events that matched the subscription in this block. Empty for a heartbeat.
        public let events: [Flow.Event]

        /// Heartbeats carry no events; they only report the last block searched.
        public var isHeartbeat: Bool { events.isEmpty }

        /// Creates a stream message from a decoded wire payload.
        ///
        /// - Parameter payload: The decoded `events` topic payload.
        public init(_ payload: WebSocketEventsPayload) {
            blockId = payload.blockId
            blockHeight = payload.blockHeight
            blockTimestamp = payload.blockTimestamp
            messageIndex = payload.messageIndex
            events = payload.events
        }

        /// Returns the events whose type equals `type` exactly.
        ///
        /// - Parameter type: A fully qualified event type, such as `A.<address>.<Contract>.<Event>`.
        /// - Returns: The matching events, in their original order.
        public func events(ofType type: String) -> [Flow.Event] {
            events.filter { $0.type == type }
        }
    }
}
