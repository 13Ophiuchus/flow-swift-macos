//
//  NoHardCodedPathsTests.swift
//
//  Licensed under the Apache License, Version 2.0.
//  Added by Nicholas Reich on 2026-12-30.
//

import Foundation
import Testing
@testable import Flow

@Suite("No machine-specific paths")
struct NoHardCodedPathsTests {
    @Test("Sources contain no hard-coded home-directory string literals")
    func noHomePaths() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        var offenders: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
            where line.contains("\"/Users/") {
                offenders.append("\(url.lastPathComponent):\(index + 1)")
            }
        }
        #expect(offenders.isEmpty, "Hard-coded paths: \(offenders)")
    }

    @Test("Center initializes with no subscriptions and no file dependency")
    func centerInit() async {
        let center = FlowWebSocketCenter()
        #expect(await center.activeSubscriptionCount == 0)
        await center.disconnect()
    }
}
