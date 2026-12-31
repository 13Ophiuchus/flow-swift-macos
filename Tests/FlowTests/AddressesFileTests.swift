//
//  AddressesFileTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing

@Suite("Bundled addresses.json")
struct AddressesFileTests {
    @Test("Is strict JSON with non-empty testnet and mainnet maps")
    func isValidJSON() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent("Sources/Cadence/CommonCadence/addresses.json")
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: [String: String]]
        let json = try #require(object)

        for network in ["testnet", "mainnet"] {
            let map = try #require(json[network])
            #expect(!map.isEmpty)
            #expect(map.values.allSatisfy { $0.hasPrefix("0x") })
        }
    }
}
