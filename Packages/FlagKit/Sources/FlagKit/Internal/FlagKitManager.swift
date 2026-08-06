//
//  FlagKitManager.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Central coordinator for the SDK.
///
/// Modeled as an `actor` because it funnels all mutating, order-sensitive work —
/// building the cache, loading it into the snapshot, refreshing from remote — through
/// a single serialized domain. It owns the configuration and drives the
/// synchronously-readable ``FlagSnapshotStore`` that public reads observe.
///
/// It also integrates a ``NetworkMonitor``: manual `refresh()` is gated on
/// connectivity (offline serves cache), and the SDK auto-refreshes when the
/// connection is restored.
actor FlagKitManager {

    private let snapshot: FlagSnapshotStore
    private var config: FlagKitConfig?
    private var repository: FlagRepository?
    private let injectedRepository: FlagRepository?
    private var networkMonitor: NetworkMonitor?
    private var networkTask: Task<Void, Never>?
    private var logger = FlagKitLogger(enabled: false)

    /// - Parameter repository: injected by tests; when `nil`, `initialize` builds the
    ///   real SwiftData-backed repository.
    init(snapshot: FlagSnapshotStore, repository: FlagRepository? = nil) {
        self.snapshot = snapshot
        self.injectedRepository = repository
    }

    var isInitialized: Bool { config != nil }

    func initialize(config: FlagKitConfig, networkMonitor: NetworkMonitor? = nil) async {
        self.config = config
        self.logger = FlagKitLogger(enabled: config.debugMode)
        self.networkMonitor = networkMonitor

        let repository = injectedRepository ?? Self.makeRepository(config: config, logger: logger)
        self.repository = repository

        // Offline-first: hydrate the read snapshot from the cache right away.
        let cached = await repository?.loadCachedFlags() ?? []
        snapshot.replaceRecords(cached)

        if let networkMonitor {
            observeNetwork(networkMonitor)
        }

        logger.log("Initialized (apiKey: \(config.apiKey)) — hydrated \(cached.count) cached flag(s)")
    }

    /// Pulls the latest flags from remote, caches them, and publishes them to the
    /// read snapshot. Offline-first: when offline, or if the remote fetch fails, the
    /// previously hydrated cache stays in place and reads keep working — never throws.
    func refresh() async {
        guard isInitialized, let repository else {
            logger.warning("refresh() called before initialize(config:)")
            return
        }
        guard isOnline else {
            logger.log("refresh() skipped — offline; serving cached flags")
            return
        }
        do {
            let records = try await repository.refresh()
            snapshot.replaceRecords(records)
            logger.log("Published \(records.count) remote flag(s) to snapshot")
        } catch {
            logger.warning("Refresh failed (\(error)); continuing to serve cached flags")
        }
    }

    var isOnline: Bool {
        networkMonitor?.currentValue ?? true
    }

    func cacheStatus() async -> CacheStatus {
        await repository?.cacheStatus(now: Date()) ?? .empty
    }

    func lastRefreshDate() async -> Date? {
        await repository?.lastRefreshDate()
    }

    /// Aggregated runtime state for diagnostics and the debug dashboard.
    func stats() async -> FlagKitStats {
        let records = snapshot.allRecords()
        var sourceCounts: [FlagSource: Int] = [:]
        for record in records {
            sourceCounts[record.source, default: 0] += 1
        }
        return FlagKitStats(
            flagCount: records.count,
            sourceCounts: sourceCounts,
            cacheStatus: await cacheStatus(),
            lastRefresh: await lastRefreshDate(),
            isOnline: isOnline,
            isInitialized: isInitialized
        )
    }

    /// Clears both the in-memory snapshot and the persistent cache.
    func clearCache() async {
        snapshot.clear()
        await repository?.clear()
    }

    /// Tears down SDK state.
    func shutdown() {
        logger.log("shutdown() — clearing in-memory state")
        networkTask?.cancel()
        networkTask = nil
        networkMonitor = nil
        snapshot.clear()
        config = nil
        repository = nil
        logger = FlagKitLogger(enabled: false)
    }

    // MARK: - Network observation

    /// Auto-refreshes when connectivity is restored (offline → online transition).
    private func observeNetwork(_ monitor: NetworkMonitor) {
        networkTask?.cancel()
        networkTask = Task { [weak self] in
            var wasOffline = false
            for await online in monitor.isOnline {
                if online && wasOffline {
                    await self?.refresh()
                }
                wasOffline = !online
            }
        }
    }

    // MARK: - Composition

    /// Builds the real repository, degrading to a no-op cache if the SwiftData
    /// container cannot be created (reads still work, falling back to defaults).
    private static func makeRepository(config: FlagKitConfig, logger: FlagKitLogger) -> FlagRepository? {
        do {
            let container = try FlagStoreFactory.makeContainer()
            let store = FlagStore(modelContainer: container)
            return DefaultFlagRepository(
                remote: FakeRemoteConfigService(),
                store: store,
                metadata: UserDefaultsMetadataStore(),
                policy: CachePolicy(config: config),
                logger: logger
            )
        } catch {
            logger.warning("Failed to build flag cache container: \(error)")
            return nil
        }
    }
}
