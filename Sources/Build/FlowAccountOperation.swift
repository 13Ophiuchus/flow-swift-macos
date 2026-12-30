//
//  FlowAccountOperation.swift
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

import BigInt
import Foundation

/// Raw values of Cadence's `SignatureAlgorithm` enum.
public enum FlowAccountKeySignatureAlgorithm: UInt8, Sendable {
    case ecdsaP256 = 1
    case ecdsaSecp256k1 = 2
}

/// Raw values of Cadence's `HashAlgorithm` enum.
public enum FlowAccountKeyHashAlgorithm: UInt8, Sendable {
    case sha2_256 = 1
    case sha3_256 = 3
}

/// Account and contract management transactions with least-privilege entitlements.
public enum FlowAccountOperation: Sendable, Equatable {
    /// `publicKeyHex`: raw 64-byte P-256/secp256k1 public key as hex, no `0x` prefix.
    case createAccount(
        publicKeyHex: String,
        signatureAlgorithm: FlowAccountKeySignatureAlgorithm,
        hashAlgorithm: FlowAccountKeyHashAlgorithm,
        weight: Decimal
    )
    case addContract(name: String, code: String)
    case updateContract(name: String, code: String)
    case removeContract(name: String)

    public var cadence: String {
        switch self {
        case .createAccount:
            return """
            transaction(publicKey: String, signatureAlgorithm: UInt8, hashAlgorithm: UInt8, weight: UFix64) {
                prepare(signer: auth(BorrowValue, Storage) &Account) {
                    let key = PublicKey(
                        publicKey: publicKey.decodeHex(),
                        signatureAlgorithm: SignatureAlgorithm(rawValue: signatureAlgorithm)
                            ?? panic("Invalid signature algorithm")
                    )
                    let account = Account(payer: signer)
                    account.keys.add(
                        publicKey: key,
                        hashAlgorithm: HashAlgorithm(rawValue: hashAlgorithm)
                            ?? panic("Invalid hash algorithm"),
                        weight: weight
                    )
                }
            }
            """
        case .addContract:
            return """
            transaction(name: String, code: String) {
                prepare(signer: auth(AddContract) &Account) {
                    signer.contracts.add(name: name, code: code.utf8)
                }
            }
            """
        case .updateContract:
            return """
            transaction(name: String, code: String) {
                prepare(signer: auth(UpdateContract) &Account) {
                    signer.contracts.update(name: name, code: code.utf8)
                }
            }
            """
        case .removeContract:
            return """
            transaction(name: String) {
                prepare(signer: auth(RemoveContract) &Account) {
                    signer.contracts.remove(name: name)
                }
            }
            """
        }
    }

    public var arguments: [Flow.Argument] {
        switch self {
        case let .createAccount(publicKeyHex, signatureAlgorithm, hashAlgorithm, weight):
            return [
                Flow.Argument(value: .string(publicKeyHex)),
                Flow.Argument(value: .uint8(signatureAlgorithm.rawValue)),
                Flow.Argument(value: .uint8(hashAlgorithm.rawValue)),
                Flow.Argument(value: .ufix64(weight)),
            ]
        case let .addContract(name, code), let .updateContract(name, code):
            return [
                Flow.Argument(value: .string(name)),
                Flow.Argument(value: .string(code)),
            ]
        case let .removeContract(name):
            return [Flow.Argument(value: .string(name))]
        }
    }
}

@FlowActor
public extension Flow {
    /// Builds an unsigned transaction for an account/contract operation.
    /// Signing and sending stay with the caller's `FlowSigner`s.
    func buildAccountOperation(
        _ operation: FlowAccountOperation,
        payer: Flow.Address,
        proposerKey: Flow.TransactionProposalKey,
        authorizer: Flow.Address? = nil,
        limit: UInt64 = 9999
    ) async throws -> Flow.Transaction {
        try await buildTransaction(
            script: operation.cadence,
            agrument: operation.arguments,
            authorizer: [authorizer ?? payer],
            payerAddress: payer,
            proposerKey: proposerKey,
            limit: BigUInt(limit)
        )
    }
}
