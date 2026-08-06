//
//  Hashing.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Stable, process-independent hashing for rollout bucketing.
///
/// Swift's built-in `Hasher` is seeded randomly per process, so it can't be used to
/// assign a user a *consistent* rollout bucket across launches or devices. FNV-1a is
/// a small, well-distributed, fully deterministic hash — the same input always yields
/// the same 64-bit output everywhere.
enum Hashing {

    static func fnv1a(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325 // FNV offset basis
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3 // FNV prime
        }
        return hash
    }

    /// Maps `key + userId` into a stable bucket in `0...99`.
    static func bucket(key: String, userId: String) -> Int {
        Int(fnv1a("\(key):\(userId)") % 100)
    }
}
