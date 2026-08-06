//
//  CacheLayerTests.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Testing
import Foundation
import SwiftData
@testable import FlagKit

// MARK: - Test helpers

/// In-memory metadata store so cache-status tests don't touch `UserDefaults`.
private final class InMemoryMetadataStore: MetadataStore, @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date?
    func lastRefreshDate() -> Date? { lock.withLock { date } }
    func setLastRefreshDate(_ newDate: Date?) { lock.withLock { date = newDate } }
}

private func makeInMemoryStore() throws -> FlagStore {
    let container = try FlagStoreFactory.makeContainer(inMemory: true)
    return FlagStore(modelContainer: container)
}

private func flag(
    _ key: String,
    _ value: String,
    _ type: FlagType = .string,
    source: FlagSource = .remote,
    updated: Date = Date(timeIntervalSince1970: 1_000),
    rolloutPercentage: Int = 100,
    targetingRules: [TargetingRule] = []
) -> FlagRecord {
    FlagRecord(
        flag: FeatureFlag(key: key, value: value, type: type, source: source, lastUpdated: updated),
        rolloutPercentage: rolloutPercentage,
        targetingRules: targetingRules
    )
}

// MARK: - Storage (SwiftData, in-memory container)

@Suite("FlagStore — SwiftData CRUD")
struct FlagStoreTests {

    @Test("save then read back all flags")
    func saveAndReadAll() async throws {
        let store = try makeInMemoryStore()
        try await store.saveAll([flag("a", "1", .int), flag("b", "modern", .string)])

        let all = try await store.fetchAll()
        #expect(all.count == 2)
        #expect(all.map(\.key) == ["a", "b"]) // sorted by key
    }

    @Test("read a single flag by key")
    func readByKey() async throws {
        let store = try makeInMemoryStore()
        try await store.saveAll([flag("home_theme", "modern", .string)])

        let found = try await store.fetch(key: "home_theme")
        #expect(found?.value == "modern")
        #expect(try await store.fetch(key: "missing") == nil)
    }

    @Test("saving an existing key updates instead of duplicating")
    func upsertUpdates() async throws {
        let store = try makeInMemoryStore()
        try await store.saveAll([flag("feed_page_size", "20", .int)])
        try await store.saveAll([flag("feed_page_size", "30", .int)])

        #expect(try await store.count() == 1)
        #expect(try await store.fetch(key: "feed_page_size")?.value == "30")
    }

    @Test("clear removes every flag")
    func clearEmptiesStore() async throws {
        let store = try makeInMemoryStore()
        try await store.saveAll([flag("a", "1"), flag("b", "2")])
        #expect(try await store.count() == 2)

        try await store.clear()
        #expect(try await store.count() == 0)
        #expect(try await store.fetchAll().isEmpty)
    }
}

// MARK: - Cache policy transitions

@Suite("CachePolicy — status transitions")
struct CachePolicyTests {

    // refresh at 60s, expire at 600s
    private let policy = CachePolicy(refreshInterval: 60, cacheExpiration: 600)
    private let anchor = Date(timeIntervalSince1970: 10_000)

    @Test("empty when no flags or no timestamp")
    func empty() {
        #expect(policy.status(flagCount: 0, lastRefresh: anchor, now: anchor) == .empty)
        #expect(policy.status(flagCount: 5, lastRefresh: nil, now: anchor) == .empty)
    }

    @Test("fresh within the refresh interval")
    func fresh() {
        let now = anchor.addingTimeInterval(30) // age 30s < 60s
        #expect(policy.status(flagCount: 3, lastRefresh: anchor, now: now) == .fresh)
    }

    @Test("stale between refresh interval and expiration")
    func stale() {
        let now = anchor.addingTimeInterval(120) // 60s ≤ 120s < 600s
        #expect(policy.status(flagCount: 3, lastRefresh: anchor, now: now) == .stale)
    }

    @Test("expired at or beyond expiration")
    func expired() {
        let now = anchor.addingTimeInterval(600) // age == expiration
        #expect(policy.status(flagCount: 3, lastRefresh: anchor, now: now) == .expired)
    }

    @Test("policy derives seconds from a FlagKitConfig")
    func fromConfig() {
        let config = FlagKitConfig(
            apiKey: "k",
            refreshInterval: .seconds(90),
            cacheExpiration: .seconds(3600)
        )
        let policy = CachePolicy(config: config)
        #expect(policy.refreshInterval == 90)
        #expect(policy.cacheExpiration == 3600)
    }
}

// MARK: - Repository behavior

@Suite("DefaultFlagRepository")
struct FlagRepositoryTests {

    private func makeRepository(
        metadata: MetadataStore
    ) throws -> DefaultFlagRepository {
        let store = try makeInMemoryStore()
        return DefaultFlagRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: []),
            store: store,
            metadata: metadata,
            policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
            logger: FlagKitLogger(enabled: false)
        )
    }

    @Test("caching persists flags and stamps last-refresh")
    func cachePersists() async throws {
        let metadata = InMemoryMetadataStore()
        let repository = try makeRepository(metadata: metadata)

        #expect(await repository.lastRefreshDate() == nil)
        await repository.cache([flag("a", "true", .boolean), flag("b", "5", .int)])

        let loaded = await repository.loadCachedFlags()
        #expect(loaded.count == 2)
        #expect(await repository.lastRefreshDate() != nil)
    }

    @Test("loaded flags are resolved with the cache source")
    func loadedFlagsAreCacheSourced() async throws {
        let repository = try makeRepository(metadata: InMemoryMetadataStore())
        await repository.cache([flag("a", "true", .boolean, source: .remote)])

        let loaded = await repository.loadCachedFlags()
        #expect(loaded.first?.source == .cache)
    }

    @Test("cache status reflects contents and age")
    func cacheStatusReflectsState() async throws {
        let metadata = InMemoryMetadataStore()
        let repository = try makeRepository(metadata: metadata)

        #expect(await repository.cacheStatus(now: Date()) == .empty)

        let cachedAt = Date(timeIntervalSince1970: 10_000)
        metadata.setLastRefreshDate(cachedAt)
        await repository.cache([flag("a", "1")]) // resets last-refresh to ~now
        metadata.setLastRefreshDate(cachedAt)     // pin it for deterministic aging

        #expect(await repository.cacheStatus(now: cachedAt.addingTimeInterval(10)) == .fresh)
        #expect(await repository.cacheStatus(now: cachedAt.addingTimeInterval(120)) == .stale)
        #expect(await repository.cacheStatus(now: cachedAt.addingTimeInterval(700)) == .expired)
    }

    @Test("clear removes flags and last-refresh")
    func clearResetsEverything() async throws {
        let metadata = InMemoryMetadataStore()
        let repository = try makeRepository(metadata: metadata)
        await repository.cache([flag("a", "1")])

        await repository.clear()
        #expect(await repository.loadCachedFlags().isEmpty)
        #expect(await repository.lastRefreshDate() == nil)
        #expect(await repository.cacheStatus(now: Date()) == .empty)
    }
}

// MARK: - Manager hydration (offline-first)

@Suite("FlagKitManager — cache hydration")
struct FlagKitManagerHydrationTests {

    @Test("initialize hydrates the snapshot from the cache")
    func hydratesSnapshotOnInit() async throws {
        let store = try makeInMemoryStore()
        let repository = DefaultFlagRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: []),
            store: store,
            metadata: InMemoryMetadataStore(),
            policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
            logger: FlagKitLogger(enabled: false)
        )
        // Pre-seed the cache as if a previous session had refreshed.
        await repository.cache([
            flag("new_home_screen", "true", .boolean),
            flag("feed_page_size", "30", .int)
        ])

        let snapshot = FlagSnapshotStore()
        let manager = FlagKitManager(snapshot: snapshot, repository: repository)
        await manager.initialize(config: FlagKitConfig(apiKey: "k"))

        #expect(snapshot.count == 2)
        #expect(snapshot.boolValue(for: "new_home_screen") == true)
        #expect(snapshot.intValue(for: "feed_page_size") == 30)
        #expect(snapshot.flag(for: "new_home_screen")?.source == .cache)
    }

    @Test("clearCache empties snapshot and cache")
    func clearCacheEmptiesEverything() async throws {
        let store = try makeInMemoryStore()
        let metadata = InMemoryMetadataStore()
        let repository = DefaultFlagRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: []),
            store: store,
            metadata: metadata,
            policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
            logger: FlagKitLogger(enabled: false)
        )
        await repository.cache([flag("a", "1")])

        let snapshot = FlagSnapshotStore()
        let manager = FlagKitManager(snapshot: snapshot, repository: repository)
        await manager.initialize(config: FlagKitConfig(apiKey: "k"))
        #expect(snapshot.count == 1)

        await manager.clearCache()
        #expect(snapshot.count == 0)
        #expect(await repository.loadCachedFlags().isEmpty)
    }
}
