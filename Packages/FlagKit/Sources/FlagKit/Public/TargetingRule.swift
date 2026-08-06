//
//  TargetingRule.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A single targeting condition attached to a flag.
///
/// A flag can be gated so it only enables for matching evaluation contexts, e.g.
/// `country == "PK"`, `appVersion >= "2.0"`, or `userId` ending in `"5"`. Rules on a
/// flag are combined with **AND** — every rule must match. `Codable` so the remote
/// payload can carry rules directly.
public struct TargetingRule: Sendable, Codable, Equatable {

    /// The context attribute a rule inspects.
    public enum Attribute: String, Sendable, Codable {
        case country
        case appVersion
        case userId
    }

    /// How the attribute is compared to ``value``.
    public enum Operator: String, Sendable, Codable {
        case equals
        case notEquals
        case greaterThanOrEqual
        case lessThanOrEqual
        case hasPrefix
        case hasSuffix
        case contains
    }

    public let attribute: Attribute
    public let `operator`: Operator
    public let value: String

    public init(attribute: Attribute, operator: Operator, value: String) {
        self.attribute = attribute
        self.operator = `operator`
        self.value = value
    }
}
