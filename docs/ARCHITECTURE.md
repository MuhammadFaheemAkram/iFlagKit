# Architecture

## Component map

```
Public API (FlagKit facade — a caseless enum namespace)
   │
   ├── FlagSnapshotStore   (Sendable, OSAllocatedUnfairLock)   ← synchronous reads
   ├── ContextBox          (Sendable, OSAllocatedUnfairLock)   ← targeting/rollout context
   ├── FlagEvaluator       (pure)  ── RolloutEvaluator + TargetingEvaluator
   │
   └── FlagKitManager (actor)      ← async coordination
          ├── FlagRepository (protocol)
          │      └── DefaultFlagRepository
          │             ├── FlagStore (@ModelActor)  ── SwiftData FlagEntity (own container)
          │             ├── RemoteConfigService (protocol) ── FakeRemoteConfigService (bundled JSON)
          │             ├── MetadataStore (protocol) ── UserDefaultsMetadataStore (last-refresh)
          │             └── CachePolicy (pure)
          └── NetworkMonitor (protocol) ── NWNetworkMonitor / FakeNetworkMonitor
```

## Layers (top-down)

1. **Facade (`FlagKit`)** — the only public entry point. Delegates reads to the snapshot +
   evaluator, and coordination to the manager. Holds no mutable state itself.
2. **Read path** — `FlagSnapshotStore` (values + rollout/targeting) and `ContextBox` (context),
   both lock-guarded and synchronous, consumed by the pure `FlagEvaluator`.
3. **Coordination (`FlagKitManager` actor)** — configuration, cache hydration, refresh,
   network observation. Serializes all writes to the snapshot.
4. **Repository (`FlagRepository`)** — hides data sources; turns remote/storage failures into
   safe fallbacks. The single seam the manager depends on.
5. **Data sources** — SwiftData store (`FlagStore`), fake remote (`RemoteConfigService`),
   lightweight metadata (`MetadataStore`), and connectivity (`NetworkMonitor`).

## Data flow

**Launch / hydrate (offline-first):**
```
initialize → manager builds repository → repository.loadCachedFlags()
           → FlagStore.fetchAll() (SwiftData) → [FlagRecord] (source: .cache)
           → snapshot.replaceRecords(...)      → reads immediately available
```

**Refresh (online):**
```
refresh → manager gates on NetworkMonitor.currentValue
        → repository.refresh() → RemoteConfigService.fetchFlags() → [FlagDTO]
        → map → [FlagRecord] (source: .remote) → cache (persist + stamp) → snapshot.replaceRecords
```

**Read / evaluate (synchronous):**
```
isEnabled(key, userId) → snapshot.record(for:) → FlagEvaluator
    base value truthy? AND targeting matches context? AND rollout bucket < percentage?
```

## Concurrency model

- **Actor** for ordered mutation (`FlagKitManager`, and `FlagStore` via `@ModelActor`).
- **Lock-guarded `Sendable` classes** for synchronous shared reads (`FlagSnapshotStore`,
  `ContextBox`, monitor `currentValue`).
- **`AsyncStream`** for connectivity changes, observed by a cancellable `Task` inside the manager.
- Non-`Sendable` types (`@Model` `FlagEntity`, `ModelContext`) never leave their actor.
- Value types crossing domains (`FlagKitConfig`, `FeatureFlag`, `FlagRecord`, `TargetingRule`, …)
  are `Sendable`.

## Why these choices

- **Facade as `enum`** — a caseless enum can't be instantiated; idiomatic Swift namespace for a
  static-only API.
- **Snapshot/actor split** — lets the public API be synchronous *and* concurrency-safe.
- **Own SwiftData container** — the SDK must not collide with or depend on a host app's store.
- **Protocol seams everywhere** — fakes for tests/demo today, real implementations later, no
  caller changes.

See [SDK_DESIGN.md](SDK_DESIGN.md) for the rationale and [TESTING.md](TESTING.md) for how each
layer is verified.
