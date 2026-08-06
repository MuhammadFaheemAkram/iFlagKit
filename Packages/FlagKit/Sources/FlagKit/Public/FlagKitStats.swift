//
//  FlagKitStats.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// A snapshot of the SDK's runtime state, for diagnostics and the debug dashboard.
public struct FlagKitStats: Sendable {

    /// Number of flags currently held.
    public let flagCount: Int

    /// How many active flags resolved from each source.
    public let sourceCounts: [FlagSource: Int]

    public let cacheStatus: CacheStatus
    public let lastRefresh: Date?
    public let isOnline: Bool
    public let isInitialized: Bool

    public init(
        flagCount: Int,
        sourceCounts: [FlagSource: Int],
        cacheStatus: CacheStatus,
        lastRefresh: Date?,
        isOnline: Bool,
        isInitialized: Bool
    ) {
        self.flagCount = flagCount
        self.sourceCounts = sourceCounts
        self.cacheStatus = cacheStatus
        self.lastRefresh = lastRefresh
        self.isOnline = isOnline
        self.isInitialized = isInitialized
    }
}
