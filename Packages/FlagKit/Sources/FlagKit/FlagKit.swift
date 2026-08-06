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
    private static let contextBox = ContextBox()
    private static let evaluator = FlagEvaluator()

    // MARK: Lifecycle

    /// Bootstraps the SDK. Safe to call once, early in app launch.
    public static func initialize(config: FlagKitConfig) {
        // Derive a default targeting context (locale + app version), preserving any
        // userId the host set before initializing.
        contextBox.set(.makeDefault(userId: contextBox.context.userId))
        Task { await manager.initialize(config: config) }
    }

    /// Sets the targeting/rollout context (country, app version, userId, custom
    /// attributes). Overrides the auto-derived default.
    public static func setContext(_ context: EvaluationContext) {
        contextBox.set(context)
    }

    /// Sets just the ambient userId used by targeting and rollout.
    public static func setUserId(_ userId: String?) {
        contextBox.setUserId(userId)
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
        contextBox.set(EvaluationContext())
        Task { await manager.shutdown() }
    }

    // MARK: Typed reads

    /// Returns whether a flag is enabled for the ambient context, applying targeting
    /// rules and (if a userId is set) percentage rollout. Falls back to `defaultValue`
    /// when the flag is absent.
    public static func isEnabled(_ key: String, default defaultValue: Bool = false) -> Bool {
        evaluate(key, userId: contextBox.context.userId, default: defaultValue)
    }

    /// Deterministic per-user variant: the same `key + userId` always resolves the same
    /// way, and the userId drives the rollout bucket and any `userId` targeting rules.
    public static func isEnabled(_ key: String, userId: String, default defaultValue: Bool = false) -> Bool {
        evaluate(key, userId: userId, default: defaultValue)
    }

    private static func evaluate(_ key: String, userId: String?, default defaultValue: Bool) -> Bool {
        guard let record = snapshot.record(for: key) else { return defaultValue }
        var context = contextBox.context
        context.userId = userId ?? context.userId
        return evaluator.isEnabled(record: record, context: context, default: defaultValue)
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
