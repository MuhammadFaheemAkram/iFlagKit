//
//  RolloutEvaluator.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Deterministic percentage-rollout decisions.
///
/// A user's bucket (`0...99`) is derived from a stable hash of `key + userId`, so the
/// same user always lands in the same bucket for a given flag. A user is included
/// when their bucket is **below** the rollout percentage — so 10/25/50/100% behave as
/// expected, and raising a rollout only ever *adds* users (never flips existing ones out).
struct RolloutEvaluator: Sendable {

    func bucket(key: String, userId: String) -> Int {
        Hashing.bucket(key: key, userId: userId)
    }

    func isIncluded(key: String, userId: String, percentage: Int) -> Bool {
        if percentage >= 100 { return true }
        if percentage <= 0 { return false }
        return bucket(key: key, userId: userId) < percentage
    }
}
