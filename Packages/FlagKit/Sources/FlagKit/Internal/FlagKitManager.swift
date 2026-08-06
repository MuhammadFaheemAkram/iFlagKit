//
//  FlagKitManager.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Central coordinator for the SDK.
///
/// Modeled as an `actor` because later phases funnel all mutating, order-sensitive
/// work through it — refreshing from remote, writing to the cache, evaluating
/// rollouts/targeting. It owns the configuration and drives the synchronously-readable
/// ``FlagSnapshotStore`` that public reads observe.
///
/// Phase 1 scope: hold configuration and expose no-op coordination hooks so the
/// public surface is complete and the architecture is in place for Phases 2–4.
actor FlagKitManager {

    private let snapshot: FlagSnapshotStore
    private var config: FlagKitConfig?
    private var logger = FlagKitLogger(enabled: false)

    init(snapshot: FlagSnapshotStore) {
        self.snapshot = snapshot
    }

    var isInitialized: Bool { config != nil }

    func initialize(config: FlagKitConfig) {
        self.config = config
        self.logger = FlagKitLogger(enabled: config.debugMode)
        logger.log("Initialized (apiKey: \(config.apiKey), refresh: \(config.refreshInterval))")
    }

    /// Pulls the latest flags from remote. Implemented in Phase 3; a no-op for now.
    func refresh() async {
        guard isInitialized else {
            logger.warning("refresh() called before initialize(config:)")
            return
        }
        logger.log("refresh() requested — remote pipeline arrives in Phase 3")
    }

    /// Tears down SDK state. Persistent cache clearing is added in Phase 2.
    func shutdown() {
        logger.log("shutdown() — clearing in-memory state")
        snapshot.clear()
        config = nil
        logger = FlagKitLogger(enabled: false)
    }
}
