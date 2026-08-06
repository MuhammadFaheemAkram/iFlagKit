//
//  CacheStatus.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Freshness of the locally cached flag set.
///
/// Derived from how long ago the cache was last written, relative to the
/// configured `refreshInterval` and `cacheExpiration`. Offline-first means even
/// `stale` and `expired` caches are still *served*; the status only drives
/// refresh *recommendations* (and what the debug dashboard shows).
///
/// ```
/// empty    → nothing cached yet
/// fresh    → age < refreshInterval
/// stale    → refreshInterval ≤ age < cacheExpiration   (should refresh soon)
/// expired  → age ≥ cacheExpiration                     (should refresh now)
/// ```
public enum CacheStatus: String, Sendable, Equatable {
    case fresh
    case stale
    case expired
    case empty
}
