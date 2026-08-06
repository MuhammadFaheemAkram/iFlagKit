//
//  TargetingEvaluator.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Evaluates a flag's targeting rules against an ``EvaluationContext``.
///
/// Rules combine with **AND**: a flag matches only if every rule matches. A flag with
/// no rules matches unconditionally. A rule whose attribute is absent from the context
/// does not match (the context can't satisfy a condition it has no value for).
struct TargetingEvaluator: Sendable {

    func matches(rules: [TargetingRule], context: EvaluationContext) -> Bool {
        rules.allSatisfy { matches(rule: $0, context: context) }
    }

    func matches(rule: TargetingRule, context: EvaluationContext) -> Bool {
        let actual: String?
        switch rule.attribute {
        case .country: actual = context.country
        case .appVersion: actual = context.appVersion
        case .userId: actual = context.userId
        }

        guard let actual else { return false }

        switch rule.operator {
        case .equals: return actual == rule.value
        case .notEquals: return actual != rule.value
        case .hasPrefix: return actual.hasPrefix(rule.value)
        case .hasSuffix: return actual.hasSuffix(rule.value)
        case .contains: return actual.contains(rule.value)
        case .greaterThanOrEqual: return Self.compareVersions(actual, rule.value) >= 0
        case .lessThanOrEqual: return Self.compareVersions(actual, rule.value) <= 0
        }
    }

    /// Dotted-version comparison: `-1` if `a < b`, `0` if equal, `1` if `a > b`.
    /// Missing components are treated as `0` (`"2.0"` == `"2.0.0"`).
    static func compareVersions(_ a: String, _ b: String) -> Int {
        let lhs = a.split(separator: ".").map { Int($0) ?? 0 }
        let rhs = b.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(lhs.count, rhs.count)
        for index in 0..<count {
            let x = index < lhs.count ? lhs[index] : 0
            let y = index < rhs.count ? rhs[index] : 0
            if x != y { return x < y ? -1 : 1 }
        }
        return 0
    }
}
