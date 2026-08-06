//
//  FlagEvaluator.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Combines base value, targeting, and rollout into a single enable decision.
///
/// Order of evaluation for `isEnabled`:
/// 1. **Base value** — the flag's boolean value must be truthy; otherwise it's off.
/// 2. **Targeting** — every targeting rule must match the context; otherwise off.
/// 3. **Rollout** — the user's stable bucket must fall within the rollout percentage.
///
/// Partial rollouts need a stable identifier: if `context.userId` is missing, a
/// sub-100% rollout resolves to the (already-true) base value rather than guessing.
/// Value getters (`getString`/`getInt`/`getDouble`) are intentionally *not* gated —
/// only on/off decisions run through here.
struct FlagEvaluator: Sendable {

    var rollout = RolloutEvaluator()
    var targeting = TargetingEvaluator()

    func isEnabled(record: FlagRecord, context: EvaluationContext, default defaultValue: Bool) -> Bool {
        let base = FlagSnapshotStore.parseBool(record.value) ?? defaultValue
        guard base else { return false }

        guard targeting.matches(rules: record.targetingRules, context: context) else { return false }

        if record.rolloutPercentage >= 100 { return true }
        if record.rolloutPercentage <= 0 { return false }

        guard let userId = context.userId, !userId.isEmpty else {
            // No stable identifier to bucket a partial rollout — fall back to base.
            return base
        }
        return rollout.isIncluded(key: record.key, userId: userId, percentage: record.rolloutPercentage)
    }
}
