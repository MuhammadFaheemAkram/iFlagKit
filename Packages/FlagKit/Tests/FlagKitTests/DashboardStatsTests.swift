//
//  DashboardStatsTests.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Testing
import Foundation
@testable import FlagKit

// MARK: - Helpers

private final class InMemoryMetadataStore: MetadataStore, @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date?
    func lastRefreshDate() -> Date? { lock.withLock { date } }
    func setLastRefreshDate(_ newDate: Date?) { lock.withLock { date = newDate } }
}

private func makeInMemoryStore() throws -> FlagStore {
    FlagStore(modelContainer: try FlagStoreFactory.makeContainer(inMemory: true))
}

private let demoDTOs = [
    FlagDTO(key: "new_home_screen", value: "true", type: "boolean", rolloutPercentage: 100),
    FlagDTO(key: "new_checkout", value: "true", type: "boolean", rolloutPercentage: 50),
    FlagDTO(key: "feed_page_size", value: "30", type: "int")
]

private func makeManager(
    remote: RemoteConfigService,
    store: FlagStore,
    monitor: NetworkMonitor
) -> (FlagKitManager, FlagSnapshotStore) {
    let repository = DefaultFlagRepository(
        remote: remote,
        store: store,
        metadata: InMemoryMetadataStore(),
        policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
        logger: FlagKitLogger(enabled: false)
    )
    let snapshot = FlagSnapshotStore()
    return (FlagKitManager(snapshot: snapshot, repository: repository), snapshot)
}

// MARK: - Network monitor

@Suite("FakeNetworkMonitor")
struct FakeNetworkMonitorTests {

    @Test("currentValue reflects the initial state and toggles")
    func currentValueToggles() {
        let monitor = FakeNetworkMonitor(isOnline: true)
        #expect(monitor.currentValue == true)
        monitor.setOnline(false)
        #expect(monitor.currentValue == false)
        monitor.setOnline(true)
        #expect(monitor.currentValue == true)
    }

    @Test("stream emits connectivity changes")
    func streamEmits() async {
        let monitor = FakeNetworkMonitor(isOnline: true)
        var received: [Bool] = []
        let task = Task {
            var values: [Bool] = []
            for await online in monitor.isOnline {
                values.append(online)
                if values.count == 3 { break }
            }
            return values
        }
        // Give the consumer a moment, then drive changes.
        try? await Task.sleep(for: .milliseconds(20))
        monitor.setOnline(false)
        monitor.setOnline(true)
        received = await task.value
        #expect(received.contains(false))
        #expect(received.contains(true))
    }
}

// MARK: - Refresh gating on connectivity

@Suite("Manager — network gating")
struct ManagerNetworkTests {

    @Test("refresh publishes when online")
    func onlineRefreshPublishes() async throws {
        let monitor = FakeNetworkMonitor(isOnline: true)
        let (manager, snapshot) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore(),
            monitor: monitor
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"), networkMonitor: monitor)
        await manager.refresh()
        #expect(snapshot.count == demoDTOs.count)
    }

    @Test("refresh is skipped when offline and keeps existing snapshot")
    func offlineRefreshSkipped() async throws {
        let monitor = FakeNetworkMonitor(isOnline: false)
        let (manager, snapshot) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore(),
            monitor: monitor
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"), networkMonitor: monitor)
        #expect(snapshot.count == 0)          // nothing cached, offline
        await manager.refresh()
        #expect(snapshot.count == 0)          // remote not consulted while offline
        let online = await manager.isOnline
        #expect(online == false)
    }
}

// MARK: - Stats

@Suite("Manager — stats")
struct ManagerStatsTests {

    @Test("stats reflects flag count, sources, and connectivity after refresh")
    func statsAfterRefresh() async throws {
        let monitor = FakeNetworkMonitor(isOnline: true)
        let (manager, _) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore(),
            monitor: monitor
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"), networkMonitor: monitor)
        await manager.refresh()

        let stats = await manager.stats()
        #expect(stats.flagCount == demoDTOs.count)
        #expect(stats.sourceCounts[.remote] == demoDTOs.count)
        #expect(stats.isOnline == true)
        #expect(stats.isInitialized == true)
        #expect(stats.cacheStatus == .fresh)
        #expect(stats.lastRefresh != nil)
    }

    @Test("stats is empty before any load")
    func statsEmpty() async throws {
        let monitor = FakeNetworkMonitor(isOnline: true)
        let (manager, _) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: []),
            store: try makeInMemoryStore(),
            monitor: monitor
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"), networkMonitor: monitor)
        let stats = await manager.stats()
        #expect(stats.flagCount == 0)
        #expect(stats.cacheStatus == .empty)
    }
}

// MARK: - FlagDetails projection

@Suite("FlagDetails projection")
struct FlagDetailsTests {

    @Test("details expose rollout and targeting from a record")
    func detailsFromRecord() {
        let record = FlagRecord(
            flag: FeatureFlag(key: "beta", value: "true", type: .boolean, source: .remote, lastUpdated: Date()),
            rolloutPercentage: 25,
            targetingRules: [TargetingRule(attribute: .country, operator: .equals, value: "PK")]
        )
        let details = FlagDetails(record: record)
        #expect(details.id == "beta")
        #expect(details.rolloutPercentage == 25)
        #expect(details.targetingRules.first?.value == "PK")
    }
}
