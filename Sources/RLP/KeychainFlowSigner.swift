//
//  KeychainFlowSigner.swift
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
//  Added by Nicholas Reich on 2026-12-31.
//

#if canImport(CryptoKit) && canImport(Security)
    import CryptoKit
    import Foundation
    import Security

    public enum KeychainKeyStoreError: Error, Sendable, Equatable {
        case itemNotFound
        case invalidKeyData
        case unexpectedStatus(Int32)
    }

    /// Stores ECDSA P-256 private keys in the Keychain (one item per account).
    /// Key material is never logged and never leaves the process except through
    /// the Keychain APIs. Items are not synced and require an unlocked device.
    public actor KeychainKeyStore {
        public nonisolated let service: String

        public init(service: String = "io.outblock.flow.keys") {
            self.service = service
        }

        private func baseQuery(account: String) -> [String: Any] {
            [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
            ]
        }

        /// Stores `key` for `account`, replacing any existing item.
        public func store(_ key: P256.Signing.PrivateKey, account: String) throws {
            let data = key.rawRepresentation
            var add = baseQuery(account: account)
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            var status = SecItemAdd(add as CFDictionary, nil)
            if status == errSecDuplicateItem {
                status = SecItemUpdate(
                    baseQuery(account: account) as CFDictionary,
                    [kSecValueData as String: data] as CFDictionary
                )
            }
            guard status == errSecSuccess else {
                throw KeychainKeyStoreError.unexpectedStatus(status)
            }
        }

        /// Generates a new key for `account`, stores it, and returns only the public key.
        public func generateKey(account: String) throws -> P256.Signing.PublicKey {
            let key = P256.Signing.PrivateKey()
            try store(key, account: account)
            return key.publicKey
        }

        public func loadKey(account: String) throws -> P256.Signing.PrivateKey {
            var query = baseQuery(account: account)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &item)
            if status == errSecItemNotFound {
                throw KeychainKeyStoreError.itemNotFound
            }
            guard status == errSecSuccess else {
                throw KeychainKeyStoreError.unexpectedStatus(status)
            }
            guard let data = item as? Data,
                  let key = try? P256.Signing.PrivateKey(rawRepresentation: data)
            else {
                throw KeychainKeyStoreError.invalidKeyData
            }
            return key
        }

        public func publicKey(account: String) throws -> P256.Signing.PublicKey {
            try loadKey(account: account).publicKey
        }

        public func contains(account: String) -> Bool {
            var query = baseQuery(account: account)
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            return SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess
        }

        /// Deletes the item for `account`. Succeeds if it does not exist.
        public func delete(account: String) throws {
            let status = SecItemDelete(baseQuery(account: account) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainKeyStoreError.unexpectedStatus(status)
            }
        }
    }

    /// A `FlowSigner` whose private key lives in the Keychain. The key is loaded
    /// only for the duration of a signing call and signed with `P256FlowSigner`
    /// (SHA3-256 pre-hash, raw r||s signature).
    public struct KeychainFlowSigner: FlowSigner {
        /// The Flow account address this signer signs for.
        public let address: Flow.Address
        /// The index of the account key on `address` that matches the Keychain private key.
        public let keyIndex: Int
        private let store: KeychainKeyStore
        private let account: String

        /// Creates a signer backed by a Keychain item.
        ///
        /// - Parameters:
        ///   - store: The Keychain key store that holds the private key.
        ///   - account: The Keychain account name under which the key is stored.
        ///   - address: The Flow account address to sign for.
        ///   - keyIndex: The index of the account key that corresponds to the stored private key.
        public init(
            store: KeychainKeyStore,
            account: String,
            address: Flow.Address,
            keyIndex: Int
        ) {
            self.store = store
            self.account = account
            self.address = address
            self.keyIndex = keyIndex
        }

        /// Signs `signableData` with the Keychain-backed P-256 key.
        ///
        /// The key is loaded from the store for this call only. The data is hashed with
        /// SHA3-256 before signing, and the signature is returned as raw `r || s` bytes.
        ///
        /// - Parameters:
        ///   - signableData: The payload or envelope message to sign.
        ///   - transaction: The transaction being signed, if available.
        /// - Returns: The raw `r || s` signature.
        /// - Throws: Any error from loading the key from the store or from signing.
        public func sign(
            signableData: Data,
            transaction: Flow.Transaction?
        ) async throws -> Data {
            let key = try await store.loadKey(account: account)
            let signer = P256FlowSigner(key: key, address: address, keyIndex: keyIndex)
            return try await signer.sign(signableData: signableData, transaction: transaction)
        }
    }
#endif
