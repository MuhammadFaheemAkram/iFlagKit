//
//  DemoModel.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Observation
import FlagKit

/// Drives the debug dashboard and owns the demo's controllable network monitor.
///
/// The SDK is initialized with this monitor so the dashboard's online/offline toggle
/// genuinely gates the SDK's `refresh()` — flipping it offline makes refresh serve the
/// cache, and flipping back online auto-refreshes.
@MainActor
@Observable
final class DemoModel {

    private let networkMonitor = FakeNetworkMonitor(isOnline: true)
    private var didBootstrap = false

    var stats: FlagKitStats?
    var details: [FlagDetails] = []
    var isOnline = true
    var isRefreshing = false

    /// UserId used by the rollout tester.
    var userId: String = "user_123"

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        FlagKit.initialize(
            config: FlagKitConfig(apiKey: "demo_key", debugMode: true),
            networkMonitor: networkMonitor
        )
        await refresh() // initial fetch so flags appear on first launch
    }

    func reload() async {
        stats = await FlagKit.stats()
        details = FlagKit.allDetails()
        isOnline = networkMonitor.currentValue
    }

    func setOnline(_ online: Bool) {
        networkMonitor.setOnline(online)
        isOnline = online
        Task { await reload() }
    }

    func refresh() async {
        isRefreshing = true
        await FlagKit.refresh()
        await reload()
        isRefreshing = false
    }

    func clearCache() async {
        FlagKit.clearCache()
        await reload()
    }

    // MARK: Rollout tester

    func isCheckoutEnabled() -> Bool {
        FlagKit.isEnabled("new_checkout", userId: userId)
    }

    func checkoutBucket() -> Int {
        FlagKit.rolloutBucket(key: "new_checkout", userId: userId)
    }
}
