//
//  KeychainFlowSignerTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-31.
//

import CryptoSwift
@testable import Flow
import Foundation
import Testing
#if canImport(CryptoKit) && canImport(Security)
    import CryptoKit

    @Suite("KeychainKeyStore and KeychainFlowSigner")
    struct KeychainFlowSignerTests {
        private let account = "test-key"
        private let other = "other-key"

        private func withStore(
            _ body: (KeychainKeyStore) async throws -> Void
        ) async throws {
            let store = KeychainKeyStore(service: "io.outblock.flow.tests.\(UUID().uuidString)")
            do {
                try await body(store)
            } catch {
                try? await store.delete(account: account)
                try? await store.delete(account: other)
                throw error
            }
            try? await store.delete(account: account)
            try? await store.delete(account: other)
        }

        @Test("Round-trips a key through the Keychain")
        func roundTrip() async throws {
            try await withStore { store in
                let key = P256.Signing.PrivateKey()
                try await store.store(key, account: account)
                let loaded = try await store.loadKey(account: account)
                #expect(loaded.rawRepresentation == key.rawRepresentation)
                let pub = try await store.publicKey(account: account)
                #expect(pub.rawRepresentation == key.publicKey.rawRepresentation)
            }
        }

        @Test("Storing twice replaces the key without duplicating")
        func upsert() async throws {
            try await withStore { store in
                let first = P256.Signing.PrivateKey()
                let second = P256.Signing.PrivateKey()
                try await store.store(first, account: account)
                try await store.store(second, account: account)
                let loaded = try await store.loadKey(account: account)
                #expect(loaded.rawRepresentation == second.rawRepresentation)
            }
        }

        @Test("Delete is idempotent and removes the key")
        func deleteIdempotent() async throws {
            try await withStore { store in
                try await store.delete(account: account)
                try await store.store(P256.Signing.PrivateKey(), account: account)
                #expect(await store.contains(account: account))
                try await store.delete(account: account)
                try await store.delete(account: account)
                #expect(await !store.contains(account: account))
                await #expect(throws: KeychainKeyStoreError.itemNotFound) {
                    try await store.loadKey(account: account)
                }
            }
        }

        @Test("Accounts are isolated from each other")
        func isolation() async throws {
            try await withStore { store in
                let a = P256.Signing.PrivateKey()
                let b = P256.Signing.PrivateKey()
                try await store.store(a, account: account)
                try await store.store(b, account: other)
                #expect(try await store.loadKey(account: account).rawRepresentation == a.rawRepresentation)
                #expect(try await store.loadKey(account: other).rawRepresentation == b.rawRepresentation)
            }
        }

        @Test("Signer produces a valid Flow signature (SHA3-256, raw r||s)")
        func signsLikeFlow() async throws {
            try await withStore { store in
                let publicKey = try await store.generateKey(account: account)
                let signer = KeychainFlowSigner(
                    store: store,
                    account: account,
                    address: Flow.Address(hex: "0x0000000000000001"),
                    keyIndex: 0
                )
                let message = Data("ping".utf8)
                let signatureData = try await signer.sign(signableData: message, transaction: nil)
                #expect(signatureData.count == 64)
                let signature = try P256.Signing.ECDSASignature(rawRepresentation: signatureData)
                let digest = SHA3RawDigest(bytes: message.bytes.sha3(.sha256))
                #expect(publicKey.isValidSignature(signature, for: digest))
            }
        }

        @Test("Signing without a stored key throws itemNotFound")
        func missingKey() async throws {
            try await withStore { store in
                let signer = KeychainFlowSigner(
                    store: store,
                    account: account,
                    address: Flow.Address(hex: "0x0000000000000001"),
                    keyIndex: 0
                )
                await #expect(throws: KeychainKeyStoreError.itemNotFound) {
                    try await signer.sign(signableData: Data("x".utf8), transaction: nil)
                }
            }
        }
    }
#endif
