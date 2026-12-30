//
//  CadenceValue.swift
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

/// A typed, read-only view over a Cadence value from a script, event or transaction.
/// Wraps `Flow.Argument`; existing public API is unchanged.
public struct CadenceValue: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public let key: CadenceValue
        public let value: CadenceValue

        public init(key: CadenceValue, value: CadenceValue) {
            self.key = key
            self.value = value
        }
    }

    public let argument: Flow.Argument

    public init(_ argument: Flow.Argument) {
        self.argument = argument
    }

    public init(value: Flow.Cadence.FValue) {
        argument = value.toArgument()
    }

    public var rawValue: Flow.Cadence.FValue { argument.value }
    public var typeName: String { argument.type.rawValue }

    // MARK: Scalars

    public var asBool: Bool? {
        if case let .bool(v) = rawValue { return v }
        return nil
    }

    public var asString: String? {
        switch rawValue {
        case let .string(v), let .character(v): return v
        default: return nil
        }
    }

    public var asInt64: Int64? {
        switch rawValue {
        case let .int(v): return Int64(v)
        case let .int8(v): return Int64(v)
        case let .int16(v): return Int64(v)
        case let .int32(v): return Int64(v)
        case let .int64(v): return v
        default: return nil
        }
    }

    public var asInt: Int? { asInt64.flatMap { Int(exactly: $0) } }

    public var asUInt64: UInt64? {
        switch rawValue {
        case let .uint(v): return UInt64(v)
        case let .uint8(v), let .word8(v): return UInt64(v)
        case let .uint16(v), let .word16(v): return UInt64(v)
        case let .uint32(v), let .word32(v): return UInt64(v)
        case let .uint64(v), let .word64(v): return v
        default: return nil
        }
    }

    /// Fix64 / UFix64 as `Decimal`.
    public var asDecimal: Decimal? {
        switch rawValue {
        case let .fix64(v), let .ufix64(v): return v
        default: return nil
        }
    }

    public var asAddress: Flow.Address? {
        if case let .address(v) = rawValue { return v }
        return nil
    }

    // MARK: Optionals

    public var isNil: Bool {
        switch rawValue {
        case .void: return true
        case let .optional(inner): return inner == nil
        default: return false
        }
    }

    /// Inner value of an optional, `self` for non-optionals, `nil` for `nil`/`Void`.
    public var unwrapped: CadenceValue? {
        switch rawValue {
        case .void: return nil
        case let .optional(inner): return inner.map { CadenceValue(value: $0) }
        default: return self
        }
    }

    // MARK: Collections

    public var asArray: [CadenceValue]? {
        if case let .array(items) = rawValue {
            return items.map { CadenceValue(value: $0) }
        }
        return nil
    }

    /// Dictionary entries in on-chain order (Cadence keys are not always `Hashable` in Swift).
    public var asEntries: [Entry]? {
        if case let .dictionary(entries) = rawValue {
            return entries.map { Entry(key: CadenceValue($0.key), value: CadenceValue($0.value)) }
        }
        return nil
    }

    // MARK: Composites (struct / resource / event / contract / enum)

    private var composite: Flow.Argument.Event? {
        switch rawValue {
        case let .struct(e), let .resource(e), let .event(e), let .contract(e), let .enum(e):
            return e
        default:
            return nil
        }
    }

    public var compositeID: String? { composite?.id }

    public var fields: [String: CadenceValue]? {
        guard let composite else { return nil }
        return [String: CadenceValue](
            composite.fields.map { ($0.name, CadenceValue($0.value)) },
            uniquingKeysWith: { _, last in last }
        )
    }

    public subscript(field name: String) -> CadenceValue? { fields?[name] }

    // MARK: Decoding

    /// Decodes through the existing `Flow.Argument.decode` path.
    public func decode<T: Decodable>(_ type: T.Type = T.self) throws -> T {
        try argument.decode(type)
    }
}

public extension Flow.ScriptResponse {
    /// Typed view of the script result, or `nil` if the payload was not valid JSON-Cadence.
    var cadenceValue: CadenceValue? { fields.map { CadenceValue($0) } }
}
