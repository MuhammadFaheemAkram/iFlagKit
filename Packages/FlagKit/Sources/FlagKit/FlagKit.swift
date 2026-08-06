//
//  FlagKit.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// FlagKit — a lightweight, offline-first feature-flag & remote-config SDK.
///
/// `FlagKit` is a stateless namespace over a shared runtime: a synchronously-readable
/// ``FlagSnapshotStore`` for flag reads and an actor-based ``FlagKitManager`` for
/// async coordination. This keeps the public surface tiny while the internals stay
/// concurrency-safe.
///
/// ```swift
/// FlagKit.initialize(config: FlagKitConfig(apiKey: "demo_key", debugMode: true))
///
/// if FlagKit.isEnabled("new_home_screen") { /* show new UI */ }
/// let pageSize = FlagKit.getInt("feed_page_size", default: 20)
/// await FlagKit.refresh()
/// ```
///
/// > As of Phase 2 the snapshot is hydrated from a SwiftData cache at
/// > `initialize`, so previously-cached flags read immediately and offline. Remote
/// > refresh, rollouts and targeting arrive in later phases without changing this API.
public enum FlagKit {

    // MARK: Shared runtime

    private static let snapshot = FlagSnapshotStore()
    private static let manager = FlagKitManager(snapshot: snapshot)

    // MARK: Lifecycle

    /// Bootstraps the SDK. Safe to call once, early in app launch.
    public static func initialize(config: FlagKitConfig) {
        Task { await manager.initialize(config: config) }
    }

    /// Fetches the latest flags from remote (no-op until Phase 3). Reads never throw,
    /// so this never throws either — failures fall back to cache, then to defaults.
    public static func refresh() async {
        await manager.refresh()
    }

    /// Drops both the in-memory snapshot and the persistent cache.
    public static func clearCache() {
        snapshot.clear()
        Task { await manager.clearCache() }
    }

    /// Current freshness of the local cache. Drives refresh recommendations and the
    /// debug dashboard.
    public static func cacheStatus() async -> CacheStatus {
        await manager.cacheStatus()
    }

    /// When the cache was last written, if ever.
    public static func lastRefreshDate() async -> Date? {
        await manager.lastRefreshDate()
    }

    /// Tears down SDK state and releases the active configuration.
    public static func shutdown() {
        snapshot.clear()
        Task { await manager.shutdown() }
    }

    // MARK: Typed reads

    /// Returns whether a boolean flag is enabled, or `defaultValue` if it is absent.
    public static func isEnabled(_ key: String, default defaultValue: Bool = false) -> Bool {
        snapshot.boolValue(for: key) ?? defaultValue
    }

    /// Deterministic per-user variant. Rollout bucketing arrives in Phase 4; for now
    /// it resolves the same value for every user.
    public static func isEnabled(_ key: String, userId: String, default defaultValue: Bool = false) -> Bool {
        snapshot.boolValue(for: key) ?? defaultValue
    }

    public static func getString(_ key: String, default defaultValue: String) -> String {
        snapshot.stringValue(for: key) ?? defaultValue
    }

    public static func getInt(_ key: String, default defaultValue: Int) -> Int {
        snapshot.intValue(for: key) ?? defaultValue
    }

    public static func getDouble(_ key: String, default defaultValue: Double) -> Double {
        snapshot.doubleValue(for: key) ?? defaultValue
    }

    /// Returns the raw string value for a flag, or `nil` if it is not present.
    public static func getValue(_ key: String) -> String? {
        snapshot.stringValue(for: key)
    }

    // MARK: Introspection

    /// The fully-resolved flag record for a key, including its source and timestamp.
    public static func flag(for key: String) -> FeatureFlag? {
        snapshot.flag(for: key)
    }

    /// All flags currently held by the SDK. Drives the debug dashboard.
    public static func allFlags() -> [FeatureFlag] {
        snapshot.allFlags()
    }
}
