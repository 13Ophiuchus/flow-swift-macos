//
//  FlowCronExpression.swift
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

import Foundation

/// A validated 5-field cron expression as accepted by the FlowCron contract:
/// minute (0-59), hour (0-23), day of month (1-31), month (1-12),
/// day of week (0-6, 0 = Sunday). Supports `*`, `,`, `-` and `/`.
public struct FlowCronExpression: Sendable, Equatable {
    /// Normalized expression (single spaces between fields).
    public let value: String

    private static let ranges: [(name: String, min: Int, max: Int)] = [
        ("minute", 0, 59),
        ("hour", 0, 23),
        ("day of month", 1, 31),
        ("month", 1, 12),
        ("day of week", 0, 6),
    ]

    public init(_ expression: String) throws {
        let fields = expression.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard fields.count == Self.ranges.count else {
            throw Flow.FError.customError(
                msg: "Cron expression needs 5 fields, got \(fields.count)"
            )
        }
        for (field, range) in zip(fields, Self.ranges) {
            try Self.validate(field: field, name: range.name, min: range.min, max: range.max)
        }
        value = fields.joined(separator: " ")
    }

    private static func validate(field: String, name: String, min: Int, max: Int) throws {
        func fail(_ reason: String) -> Flow.FError {
            Flow.FError.customError(msg: "Invalid cron \(name) field '\(field)': \(reason)")
        }
        let items = field.split(separator: ",", omittingEmptySubsequences: false)
        for item in items {
            guard !item.isEmpty else { throw fail("empty list item") }
            let stepParts = item.split(separator: "/", omittingEmptySubsequences: false)
            guard stepParts.count <= 2 else { throw fail("multiple '/'") }
            if stepParts.count == 2 {
                guard let step = Int(stepParts[1]), step >= 1 else { throw fail("bad step") }
            }
            let base = stepParts[0]
            if base == "*" { continue }
            let bounds = base.split(separator: "-", omittingEmptySubsequences: false)
            guard bounds.count <= 2 else { throw fail("bad range") }
            var numbers: [Int] = []
            for bound in bounds {
                guard let number = Int(bound) else { throw fail("not a number") }
                guard number >= min, number <= max else {
                    throw fail("\(number) outside \(min)-\(max)")
                }
                numbers.append(number)
            }
            if numbers.count == 2, numbers[0] > numbers[1] { throw fail("range start after end") }
        }
    }
}
