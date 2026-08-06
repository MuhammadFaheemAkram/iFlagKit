//
//  FlagDetails.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A flag plus its evaluation metadata (rollout percentage and targeting rules),
/// for introspection and the debug dashboard.
///
/// The everyday public value type ``FeatureFlag`` stays minimal; `FlagDetails` is the
/// richer read model that exposes *why* a flag would enable, without leaking the
/// internal `FlagRecord`.
public struct FlagDetails: Sendable, Identifiable {

    public var id: String { flag.key }

    public let flag: FeatureFlag
    public let rolloutPercentage: Int
    public let targetingRules: [TargetingRule]

    public init(flag: FeatureFlag, rolloutPercentage: Int, targetingRules: [TargetingRule]) {
        self.flag = flag
        self.rolloutPercentage = rolloutPercentage
        self.targetingRules = targetingRules
    }
}

extension FlagDetails {
    init(record: FlagRecord) {
        self.init(
            flag: record.flag,
            rolloutPercentage: record.rolloutPercentage,
            targetingRules: record.targetingRules
        )
    }
}
