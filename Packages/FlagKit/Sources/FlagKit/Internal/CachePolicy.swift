//
//  CachePolicy.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Pure, deterministic computation of ``CacheStatus`` from the cache's age.
///
/// Kept free of `Date()` calls internally — `now` is always injected — so cache
/// transitions are trivially testable without waiting real time.
struct CachePolicy: Sendable {

    let refreshInterval: TimeInterval
    let cacheExpiration: TimeInterval

    init(refreshInterval: TimeInterval, cacheExpiration: TimeInterval) {
        self.refreshInterval = refreshInterval
        self.cacheExpiration = cacheExpiration
    }

    init(config: FlagKitConfig) {
        self.init(
            refreshInterval: config.refreshInterval.seconds,
            cacheExpiration: config.cacheExpiration.seconds
        )
    }

    func status(flagCount: Int, lastRefresh: Date?, now: Date) -> CacheStatus {
        guard flagCount > 0, let lastRefresh else { return .empty }
        let age = now.timeIntervalSince(lastRefresh)
        if age >= cacheExpiration { return .expired }
        if age >= refreshInterval { return .stale }
        return .fresh
    }
}

extension Duration {
    /// The duration expressed as fractional seconds.
    var seconds: TimeInterval {
        let parts = components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1e18
    }
}
