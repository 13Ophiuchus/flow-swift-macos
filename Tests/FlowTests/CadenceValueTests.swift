//
//  CadenceValueTests.swift
//
//  Added by Nicholas Reich on 2026-12-30.
//

@testable import Flow
import Foundation
import Testing

@Suite("CadenceValue")
struct CadenceValueTests {
    @Test func scalars() {
        #expect(CadenceValue(value: .string("hi")).asString == "hi")
        #expect(CadenceValue(value: .bool(true)).asBool == true)
        #expect(CadenceValue(value: .int(-3)).asInt == -3)
        #expect(CadenceValue(value: .uint8(7)).asUInt64 == 7)
        #expect(CadenceValue(value: .string("x")).asInt == nil)
    }

    @Test func fixedPointIsDecimal() {
        let v = CadenceValue(value: .ufix64(Decimal(string: "1.5")!))
        #expect(v.asDecimal == Decimal(string: "1.5"))
    }

    @Test func optionals() {
        #expect(CadenceValue(value: .optional(nil)).isNil)
        #expect(CadenceValue(value: .optional(nil)).unwrapped == nil)
        #expect(CadenceValue(value: .optional(.int(3))).unwrapped?.asInt == 3)
        #expect(CadenceValue(value: .int(3)).unwrapped?.asInt == 3)
    }

    @Test func arraysAndDictionaries() {
        let arr = CadenceValue(value: .array([.int(1), .int(2)]))
        #expect(arr.asArray?.compactMap(\.asInt) == [1, 2])

        let dict = CadenceValue(value: .dictionary([
            Flow.Argument.Dictionary(key: .string("a"), value: .int(1)),
        ]))
        #expect(dict.asEntries?.first?.key.asString == "a")
        #expect(dict.asEntries?.first?.value.asInt == 1)
    }

    @Test func composites() {
        let event = Flow.Argument.Event(id: "S.Test", fields: [
            .init(name: "x", value: .int(5)),
        ])
        let v = CadenceValue(value: .struct(event))
        #expect(v.compositeID == "S.Test")
        #expect(v[field: "x"]?.asInt == 5)
        #expect(v[field: "missing"] == nil)
    }

    @Test func decodesThroughExistingPath() throws {
        #expect(try CadenceValue(value: .int(7)).decode(Int.self) == 7)
    }
}
