import Foundation

//
//  FlowArgument.swift
//  Flow
//
//  Reviewed for Swift 6 concurrency & actors by Nicholas Reich on 2026-03-19.
//

import BigInt

#if canImport(SwiftUI)
    #if canImport(SwiftUI)
        #if canImport(SwiftUI)
            #if canImport(SwiftUI)
                #if canImport(SwiftUI)
                    import SwiftUI
                #endif
            #endif
        #endif
    #endif
#endif

public extension Flow {
    /// The argument for Cadence code for encoding and decoding.
    struct Argument: Codable, Equatable, Sendable {
        /// The type of the argument in `Flow.Cadence.FType`.
        public let type: Cadence.FType

        /// The value of the argument in `Flow.Cadence.FValue`.
        public let value: Cadence.FValue

        /// Keys used to encode and decode a `Flow.Argument` (`type` and `value`).
        public enum CodingKeys: String, CodingKey {
            case type
            case value
        }

        /// Encode argument into JSON data.
        /// Uses a local encoder with `.sortedKeys` — identical to `Flow.shared.encoder`
        /// but avoids a `@FlowActor`-isolated access from a nonisolated context.
        public var jsonData: Data? {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return try? encoder.encode(self)
        }

        /// Encode argument into JSON string.
        public var jsonString: String? {
            guard let data = jsonData else { return nil }
            return String(data: data, encoding: .utf8)
        }

        /// Initial argument with type and value.
        public init(type: Cadence.FType, value: Flow.Cadence.FValue) {
            self.type = type
            self.value = value
        }

        /// Initial argument with value in `Flow.Cadence.FValue` type.
        public init(value: Flow.Cadence.FValue) {
            type = value.type
            self.value = value
        }

        /// Internal initializer from any `FlowEncodable` value.
        /// Not public because `FlowEncodable` is an internal protocol.
        init?(_ value: FlowEncodable) {
            guard let flowArgument = value.toFlowValue() else { return nil }
            type = flowArgument.type
            self.value = flowArgument
        }

        /// Initialize from JSON data.
        public init?(jsonData: Data) {
            do {
                let result = try JSONDecoder().decode(Flow.Argument.self, from: jsonData)
                self.init(type: result.type, value: result.value)
            } catch {
                print(error)
                return nil
            }
        }

        /// Initialize from JSON string.
        public init?(jsonString: String) {
            guard let data = jsonString.data(using: .utf8) else { return nil }
            self.init(jsonData: data)
        }

        /// Decode argument from JSON.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            type = try container.decode(Cadence.FType.self, forKey: .type)

            switch type {
            case .int:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Int(s) else { value = .error; return }
                value = .int(v)
            case .uint:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt(s) else { value = .error; return }
                value = .uint(v)
            case .int8:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Int8(s) else { value = .error; return }
                value = .int8(v)
            case .uint8:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt8(s) else { value = .error; return }
                value = .uint8(v)
            case .int16:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Int16(s) else { value = .error; return }
                value = .int16(v)
            case .uint16:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt16(s) else { value = .error; return }
                value = .uint16(v)
            case .int32:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Int32(s) else { value = .error; return }
                value = .int32(v)
            case .uint32:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt32(s) else { value = .error; return }
                value = .uint32(v)
            case .int64:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Int64(s) else { value = .error; return }
                value = .int64(v)
            case .uint64:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt64(s) else { value = .error; return }
                value = .uint64(v)
            case .int128:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = BigInt(s) else { value = .error; return }
                value = .int128(v)
            case .uint128:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = BigUInt(s) else { value = .error; return }
                value = .uint128(v)
            case .int256:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = BigInt(s) else { value = .error; return }
                value = .int256(v)
            case .uint256:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = BigUInt(s) else { value = .error; return }
                value = .uint256(v)
            case .word8:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt8(s) else { value = .error; return }
                value = .word8(v)
            case .word16:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt16(s) else { value = .error; return }
                value = .word16(v)
            case .word32:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt32(s) else { value = .error; return }
                value = .word32(v)
            case .word64:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = UInt64(s) else { value = .error; return }
                value = .word64(v)
            case .fix64:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Decimal(string: s) else { value = .error; return }
                value = .fix64(v)
            case .ufix64:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue, let v = Decimal(string: s) else { value = .error; return }
                value = .ufix64(v)
            case .string:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue else { value = .error; return }
                value = .string(s)
            case .bool:
                let rawValue = try? container.decode(Bool.self, forKey: .value)
                guard let b = rawValue else { value = .error; return }
                value = .bool(b)
            case .optional:
                let rawValue = try? container.decode(Argument.self, forKey: .value)
                guard let arg = rawValue else { value = .optional(nil); return }
                value = .optional(arg.value)
            case .address:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let s = rawValue else { value = .error; return }
                value = .address(Flow.Address(hex: s))
            case .path:
                let rawValue = try? container.decode(Path.self, forKey: .value)
                guard let p = rawValue else { value = .error; return }
                value = .path(p)
            case .event:
                let rawValue = try? container.decode(Event.self, forKey: .value)
                guard let e = rawValue else { value = .error; return }
                value = .event(e)
            case .array:
                let rawValue = try? container.decode([Flow.Argument].self, forKey: .value)
                guard let arr = rawValue else { value = .error; return }
                value = .array(arr.toValue())
            case .character:
                let rawValue = try? container.decode(String.self, forKey: .value)
                guard let c = rawValue else { value = .error; return }
                value = .character(c)
            case .reference:
                let rawValue = try? container.decode(Reference.self, forKey: .value)
                guard let r = rawValue else { value = .error; return }
                value = .reference(r)
            case .struct:
                let rawValue = try? container.decode(Event.self, forKey: .value)
                guard let e = rawValue else { value = .error; return }
                value = .struct(e)
            case .resource:
                let rawValue = try? container.decode(Event.self, forKey: .value)
                guard let e = rawValue else { value = .error; return }
                value = .resource(e)
            case .dictionary:
                let rawValue = try? container.decode([Flow.Argument.Dictionary].self, forKey: .value)
                guard let d = rawValue else { value = .error; return }
                value = .dictionary(d)
            case .capability:
                let rawValue = try? container.decode(Flow.Argument.Capability.self, forKey: .value)
                guard let c = rawValue else { value = .error; return }
                value = .capability(c)
            case .enum:
                let rawValue = try? container.decode(Flow.Argument.Event.self, forKey: .value)
                guard let e = rawValue else { value = .error; return }
                value = .enum(e)
            case .contract:
                let rawValue = try? container.decode(Flow.Argument.Event.self, forKey: .value)
                guard let e = rawValue else { value = .error; return }
                value = .contract(e)
            case .type:
                let rawValue = try? container.decode(Flow.Argument.StaticType.self, forKey: .value)
                guard let t = rawValue else { value = .error; return }
                value = .type(t)
            case .void:
                value = .void
            case .undefined:
                value = .unsupported
            }
        }

        /// Encodes the argument as a JSON-Cadence object with `type` and `value` keys.
        /// - Parameter encoder: The encoder to write to.
        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(type, forKey: .type)
            try container.encode(value, forKey: .value)
        }
    }
}

extension Flow.Argument: CustomStringConvertible {
    /// A multi-line description in the form `type: value`.
    public var description: String {
        "\n\(type.rawValue): \(value.description)"
    }
}

public extension Flow.Argument {
    /// A Cadence storage path, made of a domain and an identifier (for example `/public/flowTokenVault`).
    struct Path: Codable, Equatable {
        /// The path domain, such as `storage`, `public` or `private`.
        public let domain: String
        /// The identifier that follows the domain in the path.
        public let identifier: String

        /// Creates a path.
        /// - Parameters:
        ///   - domain: The path domain.
        ///   - identifier: The path identifier.
        public init(domain: String, identifier: String) {
            self.domain = domain
            self.identifier = identifier
        }
    }

    /// A composite Cadence value such as an event, struct, resource, enum or contract, made of an ID and named fields.
    struct Event: Codable, Equatable {
        /// The identification of the event.
        public let id: String

        /// The list of value in `Flow.Argument.Event.Name` type.
        public let fields: [Name]

        /// Creates a composite value.
        /// - Parameters:
        ///   - id: The fully qualified type identifier.
        ///   - fields: The named field values.
        public init(id: String, fields: [Flow.Argument.Event.Name]) {
            self.id = id
            self.fields = fields
        }

        /// The data structure for the `fields` in `Flow.Argument.Event`.
        public struct Name: Codable, Equatable {
            /// The field name.
            public let name: String
            /// The field value.
            public let value: Flow.Argument

            /// Creates a field from a Cadence value, converting it to a `Flow.Argument`.
            /// - Parameters:
            ///   - name: The field name.
            ///   - value: The field value.
            public init(name: String, value: Flow.Cadence.FValue) {
                self.name = name
                self.value = value.toArgument()
            }

            /// Creates a field from an existing argument.
            /// - Parameters:
            ///   - name: The field name.
            ///   - value: The field value.
            public init(name: String, value: Flow.Argument) {
                self.name = name
                self.value = value
            }
        }
    }

    /// A Cadence reference value, identified by the owning account address and the borrow type.
    struct Reference: Codable, Equatable {
        /// The address of the account that owns the referenced value.
        public let address: String
        /// The type the reference was borrowed as.
        public let type: String

        /// Creates a reference.
        /// - Parameters:
        ///   - address: The owning account address.
        ///   - type: The borrow type.
        public init(address: String, type: String) {
            self.address = address
            self.type = type
        }
    }

    /// A single key-value entry of a Cadence dictionary.
    struct Dictionary: Codable, Equatable {
        /// The entry key.
        public let key: Flow.Argument
        /// The entry value.
        public let value: Flow.Argument

        /// Creates an entry from Cadence values, converting each to a `Flow.Argument`.
        /// - Parameters:
        ///   - key: The entry key.
        ///   - value: The entry value.
        public init(key: Flow.Cadence.FValue, value: Flow.Cadence.FValue) {
            self.key = key.toArgument()
            self.value = value.toArgument()
        }

        /// Creates an entry from existing arguments.
        /// - Parameters:
        ///   - key: The entry key.
        ///   - value: The entry value.
        public init(key: Flow.Argument, value: Flow.Argument) {
            self.key = key
            self.value = value
        }
    }

    /// A Cadence capability value, made of a path, an account address and a borrow type.
    struct Capability: Codable, Equatable {
        /// The path the capability points to.
        public let path: String
        /// The address of the account that issued the capability.
        public let address: String
        /// The type the capability can be borrowed as.
        public let borrowType: String

        /// Creates a capability.
        /// - Parameters:
        ///   - path: The target path.
        ///   - address: The issuing account address.
        ///   - borrowType: The borrow type.
        public init(path: String, address: String, borrowType: String) {
            self.path = path
            self.address = address
            self.borrowType = borrowType
        }
    }

    /// A static Cadence type, used by `Type` values.
    struct StaticType: Codable, Equatable, @unchecked Sendable {
        /// The kind of the static type.
        public let staticType: Flow.Cadence.Kind

        /// Creates a static type value.
        /// - Parameter staticType: The kind of the type.
        public init(staticType: Flow.Cadence.Kind) {
            self.staticType = staticType
        }
    }
}

// MARK: - Sendable Conformance for nested types

extension Flow.Argument.Path: Sendable {}
extension Flow.Argument.Reference: Sendable {}
extension Flow.Argument.Capability: Sendable {}
extension Flow.Argument.Dictionary: Sendable {}
extension Flow.Argument.Event: Sendable {}
extension Flow.Argument.Event.Name: Sendable {}
