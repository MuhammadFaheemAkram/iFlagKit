//
//  RemotePipelineTests.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Testing
import Foundation
@testable import FlagKit

// MARK: - Shared helpers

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

/// Builds a repository over explicit collaborators so tests can share a store /
/// metadata pair across two repositories (e.g. seed with a working remote, then
/// point a failing remote at the same cache).
private func makeRepository(
    remote: RemoteConfigService,
    store: FlagStore,
    metadata: MetadataStore = InMemoryMetadataStore()
) -> DefaultFlagRepository {
    DefaultFlagRepository(
        remote: remote,
        store: store,
        metadata: metadata,
        policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
        logger: FlagKitLogger(enabled: false)
    )
}

private let demoDTOs = [
    FlagDTO(key: "new_home_screen", value: "true", type: "boolean"),
    FlagDTO(key: "feed_page_size", value: "30", type: "int"),
    FlagDTO(key: "home_theme", value: "modern", type: "string"),
    FlagDTO(key: "discount_percentage", value: "15.5", type: "double")
]

// MARK: - Fake remote & bundled payload

@Suite("FakeRemoteConfigService")
struct FakeRemoteConfigServiceTests {

    @Test("decodes the bundled flags.json")
    func bundledPayloadDecodes() async throws {
        let service = FakeRemoteConfigService(latency: .zero)
        let flags = try await service.fetchFlags()
        #expect(!flags.isEmpty)
        #expect(flags.contains { $0.key == "new_home_screen" && $0.type == "boolean" })
    }

    @Test("returns override flags when provided")
    func overrideFlags() async throws {
        let service = FakeRemoteConfigService(latency: .zero, flags: demoDTOs)
        let flags = try await service.fetchFlags()
        #expect(flags == demoDTOs)
    }

    @Test("throws when the error toggle is on")
    func errorToggleThrows() async {
        let service = FakeRemoteConfigService(shouldThrowError: true, latency: .zero)
        await #expect(throws: RemoteConfigError.unreachable) {
            _ = try await service.fetchFlags()
        }
    }
}

// MARK: - Repository refresh

@Suite("Repository refresh — remote success & failure")
struct RepositoryRefreshTests {

    @Test("refresh fetches, caches, and returns remote-sourced flags")
    func refreshCachesRemote() async throws {
        let repository = makeRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore()
        )
        let flags = try await repository.refresh()

        #expect(flags.count == demoDTOs.count)
        #expect(flags.allSatisfy { $0.source == .remote })

        // The persisted copy is readable and now resolves as .cache.
        let cached = await repository.loadCachedFlags()
        #expect(cached.count == demoDTOs.count)
        #expect(cached.allSatisfy { $0.source == .cache })
        #expect(await repository.lastRefreshDate() != nil)
    }

    @Test("refresh throws on remote failure and leaves the cache untouched")
    func refreshFailureKeepsCache() async throws {
        let store = try makeInMemoryStore()
        let metadata = InMemoryMetadataStore()

        // Seed the cache with a working remote.
        let working = makeRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: store,
            metadata: metadata
        )
        _ = try await working.refresh()
        let seededAt = await working.lastRefreshDate()

        // A failing remote over the SAME store/metadata must throw and change nothing.
        let failing = makeRepository(
            remote: FakeRemoteConfigService(shouldThrowError: true, latency: .zero),
            store: store,
            metadata: metadata
        )
        await #expect(throws: RemoteConfigError.self) {
            _ = try await failing.refresh()
        }
        #expect(await failing.loadCachedFlags().count == demoDTOs.count)
        #expect(await failing.lastRefreshDate() == seededAt)
    }
}

// MARK: - Manager: publish, offline fallback, typed evaluation

@Suite("Manager refresh & offline-first evaluation")
struct ManagerRemoteTests {

    private func makeManager(
        remote: RemoteConfigService,
        store: FlagStore,
        metadata: MetadataStore = InMemoryMetadataStore()
    ) -> (FlagKitManager, FlagSnapshotStore) {
        let repository = makeRepository(remote: remote, store: store, metadata: metadata)
        let snapshot = FlagSnapshotStore()
        return (FlagKitManager(snapshot: snapshot, repository: repository), snapshot)
    }

    @Test("refresh publishes remote flags to the snapshot with .remote source")
    func refreshPublishesRemote() async throws {
        let (manager, snapshot) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore()
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"))
        #expect(snapshot.count == 0) // nothing cached yet

        await manager.refresh()
        #expect(snapshot.count == demoDTOs.count)
        #expect(snapshot.flag(for: "new_home_screen")?.source == .remote)
        #expect(snapshot.boolValue(for: "new_home_screen") == true)
        #expect(snapshot.intValue(for: "feed_page_size") == 30)
    }

    @Test("typed evaluation resolves remote values after refresh")
    func typedEvaluation() async throws {
        let (manager, snapshot) = makeManager(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: try makeInMemoryStore()
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"))
        await manager.refresh()

        #expect(snapshot.stringValue(for: "home_theme") == "modern")
        #expect(snapshot.doubleValue(for: "discount_percentage") == 15.5)
    }

    @Test("offline refresh keeps the hydrated cache and never throws")
    func offlineFallback() async throws {
        let store = try makeInMemoryStore()
        let metadata = InMemoryMetadataStore()

        // Seed a persistent cache as if a previous online session had refreshed.
        let seeder = makeRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: demoDTOs),
            store: store,
            metadata: metadata
        )
        _ = try await seeder.refresh()

        // New session: remote is down, but the store/metadata already hold the cache.
        let (manager, snapshot) = makeManager(
            remote: FakeRemoteConfigService(shouldThrowError: true, latency: .zero),
            store: store,
            metadata: metadata
        )
        await manager.initialize(config: FlagKitConfig(apiKey: "k"))
        #expect(snapshot.count == demoDTOs.count)                  // hydrated from cache
        #expect(snapshot.flag(for: "home_theme")?.source == .cache)

        await manager.refresh()                                    // remote is down
        #expect(snapshot.count == demoDTOs.count)                  // cache preserved
        #expect(snapshot.stringValue(for: "home_theme") == "modern")
    }
}
