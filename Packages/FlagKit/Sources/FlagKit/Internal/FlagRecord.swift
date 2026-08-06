//
//  FlagRecord.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// The SDK's internal, full representation of a flag: the public ``FeatureFlag``
/// projection plus the evaluation metadata (rollout percentage and targeting rules)
/// that never appears in the public value type.
///
/// The pipeline (remote → store → snapshot) carries `FlagRecord`; only the public
/// boundary projects down to `FeatureFlag`. Passthrough accessors keep call sites
/// that only care about the base flag ergonomic.
struct FlagRecord: Sendable, Equatable {

    let flag: FeatureFlag
    /// 0...100. `100` means fully rolled out; `0` means off for everyone.
    let rolloutPercentage: Int
    let targetingRules: [TargetingRule]

    init(flag: FeatureFlag, rolloutPercentage: Int = 100, targetingRules: [TargetingRule] = []) {
        self.flag = flag
        self.rolloutPercentage = min(max(rolloutPercentage, 0), 100)
        self.targetingRules = targetingRules
    }

    // MARK: Passthroughs

    var key: String { flag.key }
    var value: String { flag.value }
    var type: FlagType { flag.type }
    var source: FlagSource { flag.source }
    var lastUpdated: Date { flag.lastUpdated }

    func withSource(_ newSource: FlagSource) -> FlagRecord {
        FlagRecord(
            flag: flag.withSource(newSource),
            rolloutPercentage: rolloutPercentage,
            targetingRules: targetingRules
        )
    }
}
