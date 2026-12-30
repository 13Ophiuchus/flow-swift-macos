//
//  FlowAccountOperationTests.swift
//
//  Added by Nicholas Reich on 2026-12-30.
//

@testable import Flow
import Foundation
import Testing

@Suite("FlowAccountOperation")
struct FlowAccountOperationTests {
    @Test func addContractUsesLeastPrivilegeEntitlement() {
        let op = FlowAccountOperation.addContract(name: "Foo", code: "access(all) contract Foo {}")
        #expect(op.cadence.contains("auth(AddContract) &Account"))
        #expect(op.cadence.contains("contracts.add(name: name, code: code.utf8)"))
        #expect(!op.cadence.contains("auth(Contracts)"))
        #expect(op.arguments.count == 2)
        #expect(op.arguments[0].value.toString() == "Foo")
        #expect(op.arguments[1].value.toString() == "access(all) contract Foo {}")
    }

    @Test func updateContractTemplate() {
        let op = FlowAccountOperation.updateContract(name: "Foo", code: "x")
        #expect(op.cadence.contains("auth(UpdateContract) &Account"))
        #expect(op.cadence.contains("contracts.update(name: name, code: code.utf8)"))
        #expect(op.arguments.count == 2)
    }

    @Test func removeContractTemplate() {
        let op = FlowAccountOperation.removeContract(name: "Foo")
        #expect(op.cadence.contains("auth(RemoveContract) &Account"))
        #expect(op.cadence.contains("contracts.remove(name: name)"))
        #expect(op.arguments.count == 1)
        #expect(op.arguments[0].value.toString() == "Foo")
    }

    @Test func createAccountArguments() {
        let op = FlowAccountOperation.createAccount(
            publicKeyHex: "ab12",
            signatureAlgorithm: .ecdsaP256,
            hashAlgorithm: .sha3_256,
            weight: Decimal(1000)
        )
        #expect(op.cadence.contains("Account(payer: signer)"))
        #expect(op.cadence.contains("auth(BorrowValue, Storage) &Account"))
        #expect(op.arguments.count == 4)
        #expect(op.arguments[0].value.toString() == "ab12")
        #expect(op.arguments[1].value.toUInt8() == 1)
        #expect(op.arguments[2].value.toUInt8() == 3)
        #expect(op.arguments[3].value.toUFix64() == Decimal(1000))
    }
}
