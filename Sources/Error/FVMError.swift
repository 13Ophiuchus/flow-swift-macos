//
//  FVMError.swift
//  Flow
//
//  Created by Hao Fu on 31/10/2024.
//  Edited for Swift 6 concurrency & actors by Nicholas Reich.
//

import Foundation

/// Flow Virtual Machine error codes represented by this SDK.
///
/// Includes an SDK-specific unknown-error sentinel with raw value `-1`.
public enum FvmErrorCode: Int, CaseIterable, Sendable {
    // We use -1 for unknown error in FCL because FVM defines error codes as uint16
    // This means we have no risk of collision with FVM error codes
    /// An SDK sentinel for an unknown error, using raw value `-1`.
    case unknownError = -1

    // tx validation errors 1000 - 1049
    // Deprecated: no longer in use
    /// A transaction validation error. Retained as a legacy code; marked as no longer used.
    case txValidationError = 1000
    // Deprecated: No longer used.
    /// An invalid transaction byte size. Retained as a legacy code; marked as no longer used.
    case invalidTxByteSizeError = 1001
    // Deprecated: No longer used.
    /// An invalid transaction reference block. Retained as a legacy code; marked as no longer used.
    case invalidReferenceBlockError = 1002
    // Deprecated: No longer used.
    /// An expired transaction. Retained as a legacy code; marked as no longer used.
    case expiredTransactionError = 1003
    // Deprecated: No longer used.
    /// An invalid transaction script. Retained as a legacy code; marked as no longer used.
    case invalidScriptError = 1004
    // Deprecated: No longer used.
    /// An invalid transaction gas limit. Retained as a legacy code; marked as no longer used.
    case invalidGasLimitError = 1005
    /// An invalid proposal signature.
    case invalidProposalSignatureError = 1006
    /// An invalid proposal sequence number.
    case invalidProposalSeqNumberError = 1007
    /// An invalid transaction payload signature.
    case invalidPayloadSignatureError = 1008
    /// An invalid transaction envelope signature.
    case invalidEnvelopeSignatureError = 1009

    // base errors 1050 - 1100
    // Deprecated: No longer used.
    /// An internal Flow Virtual Machine error. Retained as a legacy code; marked as no longer used.
    case fvmInternalError = 1050
    /// An error involving a value.
    case valueError = 1051
    /// An invalid argument.
    case invalidArgumentError = 1052
    /// An invalid address.
    case invalidAddressError = 1053
    /// An invalid location.
    case invalidLocationError = 1054
    /// An account authorization error.
    case accountAuthorizationError = 1055
    /// An operation authorization error.
    case operationAuthorizationError = 1056
    /// An unsupported operation.
    case operationNotSupportedError = 1057
    /// A block height outside the supported range.
    case blockHeightOutOfRangeError = 1058

    // execution errors 1100 - 1200
    // Deprecated: No longer used.
    /// An execution error. Retained as a legacy code; marked as no longer used.
    case executionError = 1100
    /// A Cadence runtime error.
    case cadenceRuntimeError = 1101
    // Deprecated: No longer used.
    /// An attempt to encode an unsupported value. Retained as a legacy code; marked as no longer used.
    case encodingUnsupportedValue = 1102
    /// An exceeded storage capacity.
    case storageCapacityExceeded = 1103
    // Deprecated: No longer used.
    /// An exceeded gas limit. Retained as a legacy code; marked as no longer used.
    case gasLimitExceededError = 1104
    /// An exceeded event limit.
    case eventLimitExceededError = 1105
    /// An exceeded ledger interaction limit.
    case ledgerInteractionLimitExceededError = 1106
    /// A state key that exceeds the size limit.
    case stateKeySizeLimitError = 1107
    /// A state value that exceeds the size limit.
    case stateValueSizeLimitError = 1108
    /// A failure to deduct the transaction fee.
    case transactionFeeDeductionFailedError = 1109
    /// An exceeded computation limit.
    case computationLimitExceededError = 1110
    /// An exceeded memory limit.
    case memoryLimitExceededError = 1111
    /// A failure to decode an execution parameter from state.
    case couldNotDecodeExecutionParameterFromState = 1112
    /// A script execution timeout.
    case scriptExecutionTimedOutError = 1113
    /// A cancelled script execution.
    case scriptExecutionCancelledError = 1114
    /// An event encoding error.
    case eventEncodingError = 1115
    /// An invalid access to internal state.
    case invalidInternalStateAccessError = 1116
    // 1117 was never deployed and is free to use
    /// An insufficient payer balance.
    case insufficientPayerBalance = 1118

    // accounts errors 1200 - 1250
    // Deprecated: No longer used.
    /// An account error. Retained as a legacy code; marked as no longer used.
    case accountError = 1200
    /// An account that could not be found.
    case accountNotFoundError = 1201
    /// An account public key that could not be found.
    case accountPublicKeyNotFoundError = 1202
    /// An attempt to create an account that already exists.
    case accountAlreadyExistsError = 1203
    // Deprecated: No longer used.
    /// A frozen account error. Retained as a legacy code; marked as no longer used.
    case frozenAccountError = 1204
    // Deprecated: No longer used.
    /// Account storage that has not been initialized. Retained as a legacy code; marked as no longer used.
    case accountStorageNotInitializedError = 1205
    /// An account public key limit error.
    case accountPublicKeyLimitError = 1206

    // contract errors 1250 - 1300
    // Deprecated: No longer used.
    /// A contract error. Retained as a legacy code; marked as no longer used.
    case contractError = 1250
    /// A contract that could not be found.
    case contractNotFoundError = 1251
    // Deprecated: No longer used.
    /// Contract names that could not be found. Retained as a legacy code; marked as no longer used.
    case contractNamesNotFoundError = 1252

    // fvm std lib errors 1300-1400
    /// An EVM execution error.
    case evmExecutionError = 1300

    var errorTag: String {
        "[Error Code: \(String(rawValue))]"
    }
}
