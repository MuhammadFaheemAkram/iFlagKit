//
//  FeatureFlag.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// The declared value type of a feature flag.
///
/// A flag's raw value is always stored as a `String`; the type tells callers
/// (and the debug dashboard) how to interpret it.
public enum FlagType: String, Sendable, CaseIterable {
    case boolean
    case string
    case int
    case double
    case json
}

/// Where a resolved flag value came from.
///
/// Recording the source on every read makes the evaluation pipeline observable
/// (surfaced in the debug dashboard) and is central to the offline-first story:
/// `remote` beats `cache` beats `default`.
public enum FlagSource: String, Sendable, Hashable {
    case `default`
    case cache
    case remote
}

/// A single resolved feature flag.
///
/// This is the public, read-only representation handed back to host apps and the
/// debug dashboard. The internal storage/DTO types map into this.
public struct FeatureFlag: Sendable, Identifiable, Equatable {

    public var id: String { key }

    /// Unique flag identifier, e.g. `"new_home_screen"`.
    public let key: String

    /// Raw value, always stored as a string and interpreted according to ``type``.
    public let value: String

    /// Declared value type.
    public let type: FlagType

    /// Where this value was resolved from.
    public let source: FlagSource

    /// When this value was last written into the SDK.
    public let lastUpdated: Date

    public init(
        key: String,
        value: String,
        type: FlagType,
        source: FlagSource,
        lastUpdated: Date
    ) {
        self.key = key
        self.value = value
        self.type = type
        self.source = source
        self.lastUpdated = lastUpdated
    }
}
