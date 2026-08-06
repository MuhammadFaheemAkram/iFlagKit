//
//  FlagRepository.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Hides the flag data sources (cache now; remote in Phase 3) behind one seam.
///
/// The repository is the single place that knows *how* flags are stored and
/// served. The manager talks only to this protocol, which keeps the remote
/// pipeline (Phase 3) a drop-in extension rather than a rewrite.
protocol FlagRepository: Sendable {

    /// Fetches the latest flags from remote and caches them, returning them resolved
    /// with ``FlagSource/remote``. Throws if the remote fetch fails — the caller
    /// decides how to fall back (the manager keeps serving cache).
    func refresh() async throws -> [FlagRecord]

    /// Reads all persisted flags, resolved with ``FlagSource/cache``.
    func loadCachedFlags() async -> [FlagRecord]

    /// Persists the given flags and stamps the cache's last-refresh time.
    func cache(_ records: [FlagRecord]) async

    /// Current freshness of the cache.
    func cacheStatus(now: Date) async -> CacheStatus

    /// When the cache was last written, if ever.
    func lastRefreshDate() async -> Date?

    /// Removes all persisted flags and clears the last-refresh time.
    func clear() async
}

/// Cache-only repository. A remote-backed refresh is layered on in Phase 3.
///
/// Every method swallows storage errors and degrades to a safe empty/no-op result:
/// the SDK's contract is that reads never throw, so a corrupt or unavailable cache
/// must never propagate out to the host app.
final class DefaultFlagRepository: FlagRepository {

    private let remote: RemoteConfigService
    private let store: FlagStore
    private let metadata: MetadataStore
    private let policy: CachePolicy
    private let logger: FlagKitLogger

    init(
        remote: RemoteConfigService,
        store: FlagStore,
        metadata: MetadataStore,
        policy: CachePolicy,
        logger: FlagKitLogger
    ) {
        self.remote = remote
        self.store = store
        self.metadata = metadata
        self.policy = policy
        self.logger = logger
    }

    func refresh() async throws -> [FlagRecord] {
        let dtos = try await remote.fetchFlags()
        let now = Date()
        let records = dtos.map { FlagRecord(dto: $0, source: .remote, at: now) }
        // Persist first so a later crash can't lose a value we've already served.
        await cache(records)
        logger.log("Refreshed \(records.count) flag(s) from remote")
        return records
    }

    func loadCachedFlags() async -> [FlagRecord] {
        do {
            let records = try await store.fetchAll()
            logger.log("Loaded \(records.count) flag(s) from cache")
            return records.map { $0.withSource(.cache) }
        } catch {
            logger.warning("Failed to load cached flags: \(error)")
            return []
        }
    }

    func cache(_ records: [FlagRecord]) async {
        do {
            try await store.saveAll(records)
            metadata.setLastRefreshDate(Date())
            logger.log("Cached \(records.count) flag(s)")
        } catch {
            logger.warning("Failed to cache flags: \(error)")
        }
    }

    func cacheStatus(now: Date = Date()) async -> CacheStatus {
        let count = (try? await store.count()) ?? 0
        return policy.status(flagCount: count, lastRefresh: metadata.lastRefreshDate(), now: now)
    }

    func lastRefreshDate() async -> Date? {
        metadata.lastRefreshDate()
    }

    func clear() async {
        do {
            try await store.clear()
            metadata.setLastRefreshDate(nil)
            logger.log("Cleared flag cache")
        } catch {
            logger.warning("Failed to clear cache: \(error)")
        }
    }
}
