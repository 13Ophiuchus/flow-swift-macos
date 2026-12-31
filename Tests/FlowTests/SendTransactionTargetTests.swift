//
//  SendTransactionTargetTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-31.
//

@testable import Flow
import Foundation
import Testing

private struct StubSigner: FlowSigner {
    let address: Flow.Address
    let keyIndex: Int

    func sign(signableData _: Data, transaction _: Flow.Transaction?) async throws -> Data {
        Data(repeating: 7, count: 64)
    }
}

@Suite("sendTransaction(target:) transaction fields")
struct SendTransactionTargetTests {
    private let first = Flow.Address(hex: "0x0000000000000001")
    private let second = Flow.Address(hex: "0x0000000000000002")
    private let sentID = Flow.ID(
        hex: "0xaaaaaaaa00000000000000000000000000000000000000000000000000000000"
    )

    private func makeMock() -> MockFlowAccessAPI {
        let mock = MockFlowAccessAPI()
        mock.stub_latestBlock = MockFlowAccessAPI.makeBlock()
        mock.stub_account = MockFlowAccessAPI.makeAccount(
            address: "0x0000000000000001",
            sequenceNumber: 42
        )
        mock.stub_sendTransactionID = sentID
        return mock
    }

    private func makeAccess(_ mock: MockFlowAccessAPI) async -> FlowAccessActor {
        let access = FlowAccessActor()
        await access.configure(chainID: .testnet, accessAPI: mock)
        return access
    }

    @Test("Sets proposer, payer, authorizers and gas limit from the first signer")
    func setsFieldsFromFirstSigner() async throws {
        let mock = makeMock()
        let access = await makeAccess(mock)
        let target = TestCadenceTarget.logTx(test: "fields")
        let signer = StubSigner(address: first, keyIndex: 0)

        let id = try await Flow.shared.sendTransaction(
            target,
            signers: [signer],
            chainID: .testnet,
            access: access
        )

        let sent = try #require(mock.lastSentTransaction)
        let expectedAddress = first
        let expectedScript = Data(base64Encoded: target.cadenceBase64)
        let expectedArgCount = target.arguments.count
        let proposerAddress = sent.proposalKey.address
        let proposerKeyIndex = sent.proposalKey.keyIndex
        let proposerSequence = sent.proposalKey.sequenceNumber
        let payerAddress = sent.payer
        let authorizerList = sent.authorizers
        let gas = sent.gasLimit
        let scriptData = sent.script.data
        let argCount = sent.arguments.count
        let signatureCount = sent.envelopeSignatures.count

        #expect(id == sentID)
        #expect(proposerAddress == expectedAddress)
        #expect(proposerKeyIndex == 0)
        #expect(proposerSequence == 42)
        #expect(payerAddress == expectedAddress)
        #expect(authorizerList == [expectedAddress])
        #expect(gas == 9999)
        #expect(scriptData == expectedScript)
        #expect(argCount == expectedArgCount)
        #expect(signatureCount == 1)
    }

    @Test("Uses only the first signer for the transaction roles")
    func usesFirstSignerOnly() async throws {
        let mock = makeMock()
        let access = await makeAccess(mock)
        let signers: [FlowSigner] = [
            StubSigner(address: first, keyIndex: 0),
            StubSigner(address: second, keyIndex: 0),
        ]

        _ = try await Flow.shared.sendTransaction(
            TestCadenceTarget.logTx(test: "multi"),
            signers: signers,
            chainID: .testnet,
            access: access
        )

        let sent = try #require(mock.lastSentTransaction)
        let expectedAddress = first
        let proposerAddress = sent.proposalKey.address
        let payerAddress = sent.payer
        let authorizerList = sent.authorizers

        #expect(proposerAddress == expectedAddress)
        #expect(payerAddress == expectedAddress)
        #expect(authorizerList == [expectedAddress])
    }

    @Test("Throws before touching the network when no signers are given")
    func emptySignersThrow() async {
        let mock = makeMock()
        let access = await makeAccess(mock)
        let noSigners: [FlowSigner] = []

        await #expect(throws: (any Error).self) {
            try await Flow.shared.sendTransaction(
                TestCadenceTarget.logTx(test: "none"),
                signers: noSigners,
                chainID: .testnet,
                access: access
            )
        }

        let sendCalls = mock.callCount_sendTransaction
        let accountCalls = mock.callCount_getAccountAtLatestBlock
        #expect(sendCalls == 0)
        #expect(accountCalls == 0)
    }
}
