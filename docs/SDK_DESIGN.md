# SDK Design

How FlagKit is put together, and the principles behind it.

## Goals

1. **Tiny public surface.** A host app should learn the SDK in one screen. Everything that isn't
   an entry point is `internal`.
2. **Offline-first.** Reads never throw and never block on the network. A remote failure falls
   back to cache, then to the caller's default.
3. **Deterministic.** Rollouts and targeting produce the same answer for the same input, always.
4. **Concurrency-safe by construction.** Swift 6 strict concurrency; no data races.
5. **Swappable internals.** Network and storage sit behind protocols so real implementations can
   replace the fakes without touching callers.

## The public surface

```swift
// Lifecycle
FlagKit.initialize(config:networkMonitor:)
FlagKit.refresh() async
FlagKit.clearCache()
FlagKit.shutdown()

// Reads (synchronous, never throw)
FlagKit.isEnabled(_:default:)
FlagKit.isEnabled(_:userId:default:)
FlagKit.getString(_:default:) / getInt / getDouble / getValue

// Targeting/rollout context
FlagKit.setContext(_:) / setUserId(_:)

// Introspection & diagnostics (drive the dashboard)
FlagKit.stats() async -> FlagKitStats
FlagKit.allDetails() / details(for:) -> FlagDetails
FlagKit.flag(for:) / allFlags()
FlagKit.cacheStatus() async / lastRefreshDate() async
FlagKit.rolloutBucket(key:userId:)
```

Public **types**: `FlagKitConfig`, `FeatureFlag`, `FlagType`, `FlagSource`, `CacheStatus`,
`TargetingRule`, `EvaluationContext`, `FlagDetails`, `FlagKitStats`, `NetworkMonitor` (+ real/fake).

## The central design decision: reads vs coordination

Public reads are **synchronous** (`isEnabled` returns a `Bool`, not `async`), but all the
order-sensitive work (refresh, cache writes) must be serialized. FlagKit splits these:

- **`FlagSnapshotStore`** — a lock-guarded (`OSAllocatedUnfairLock`) in-memory dictionary of the
  active flags. Reads observe it synchronously; it's `Sendable`.
- **`FlagKitManager`** — an `actor` that owns configuration, the repository, and the network
  observation task. It *writes* the snapshot; it never sits on the read path.

This mirrors how LaunchDarkly/Statsig-style SDKs separate a fast local read from ordered writes.
The targeting/rollout context lives in a second lock-guarded holder (`ContextBox`) so evaluation
stays fully synchronous too.

```
                     ┌─────────────── reads (sync) ───────────────┐
   Host app  ──────► FlagKit facade ──► FlagSnapshotStore + ContextBox ──► FlagEvaluator
                          │
                          └── coordination (async) ──► FlagKitManager (actor)
                                                          ├── FlagRepository ──► FlagStore (SwiftData)
                                                          │                  └► RemoteConfigService (fake)
                                                          └── NetworkMonitor
```

## Layered models

Each layer has its own type, connected by mappers, so a change in one place doesn't ripple:

| Layer | Type | Notes |
|-------|------|-------|
| Wire | `FlagDTO` | `Codable`; what the backend returns. |
| Persistence | `FlagEntity` | SwiftData `@Model`; never leaves the store actor. |
| Domain (internal) | `FlagRecord` | value + rollout% + targeting; threaded through the pipeline. |
| Domain (public value) | `FeatureFlag` | minimal resolved flag handed to callers. |
| Introspection (public) | `FlagDetails` | flag + rollout/targeting for the dashboard. |

## Composition & dependency injection

`FlagKitManager` builds the real repository (`DefaultFlagRepository` → `FlagStore` +
`FakeRemoteConfigService` + `UserDefaultsMetadataStore`) at `initialize`, or accepts an injected
repository/monitor for tests. Everything depends on protocols (`FlagRepository`,
`RemoteConfigService`, `MetadataStore`, `NetworkMonitor`), so swapping fake↔real is a
constructor change, not a rewrite.

## Error strategy

Errors are caught at the **repository boundary** (`RemoteConfigError`, storage errors) and turned
into safe empty/no-op results. The public `refresh()` is non-throwing; reads can't throw at all.
This is what makes the offline-first contract hold under failure.

See also: [ARCHITECTURE.md](ARCHITECTURE.md), [CACHE_POLICY.md](CACHE_POLICY.md),
[ROLLOUTS.md](ROLLOUTS.md), [TARGETING.md](TARGETING.md).
