# Phase 2 Summary — Storage + Cache Layer

## Phase Goal

Give FlagKit a **persistent, offline-first cache**. Phase 1 could only ever return the
caller's default because the snapshot was empty. This phase adds the layer that makes flags
*survive app restarts* and *read while offline*: a SwiftData-backed store, a repository seam
that hides it, a cache-freshness policy, and hydration of the read snapshot at initialization.

Where it fits: this is the **data layer** of the SDK. It sits between the public facade and
the (still-to-come) remote pipeline, and it's deliberately introduced *before* remote so that
Phase 3 only has to add a data *source* — the caching/serving machinery already exists.

## What Was Implemented

- **SwiftData storage**: `FlagEntity` (`@Model`) and `FlagStore` (a `@ModelActor`) with
  `saveAll` (upsert), `fetchAll`, `fetch(key:)`, `count`, and `clear`. The SDK creates its
  **own** container (`FlagKitCache.store` in Application Support), isolated from the host app.
- **`FlagRepository` protocol + `DefaultFlagRepository`**: load cached flags (resolved as
  `.cache`), cache flags, report `cacheStatus`, expose `lastRefreshDate`, and `clear`. Every
  method swallows storage errors and degrades safely — reads never throw.
- **Cache policy**: public `CacheStatus` (`fresh` / `stale` / `expired` / `empty`) computed by
  a pure, injectable-`now` `CachePolicy` from the configured `refreshInterval` / `cacheExpiration`.
- **Metadata store**: `MetadataStore` protocol + `UserDefaultsMetadataStore` for the
  lightweight last-refresh timestamp (with an in-memory fake for tests).
- **Manager wiring**: `FlagKitManager.initialize` now builds the repository and **hydrates the
  snapshot from the cache** (offline-first); `clearCache()` clears both snapshot and disk.
- **Public API additions**: `cacheStatus()` and `lastRefreshDate()`; `clearCache()` now also
  clears persistent storage.
- **Sample app**: the dashboard shows live cache status and last-refresh time.
- **Tests**: 15 new (26 total) — SwiftData CRUD on an in-memory container, cache-policy
  transitions, repository behavior, and manager hydration.

## SDK Concepts

- **Repository pattern** — a single protocol seam over the data sources, so the remote
  pipeline is an additive change in Phase 3, not a refactor.
- **Offline-first hydration** — the cache is loaded into the fast read path *before* any
  network activity, so flags are available immediately and survive restarts.
- **Resolved source semantics** — flags read from disk are stamped `.cache`; a fresh remote
  fetch (Phase 3) will stamp `.remote`. Source is always observable.
- **Own-container isolation** — an SDK must not pollute or depend on the host's persistence.

## iOS / Swift Concepts Demonstrated

- **SwiftData**: `@Model`, `@Attribute(.unique)`, `FetchDescriptor`, `#Predicate`,
  `ModelConfiguration` (on-disk vs `isStoredInMemoryOnly`), `modelContext.delete(model:)`.
- **`@ModelActor`** — the concurrency-safe way to use SwiftData off the main actor; keeps
  non-`Sendable` `@Model` instances from escaping the actor.
- **Protocol-based DI** with an injected repository for testability.
- **Pure functions with injected `now`** for deterministic time-based tests.
- **`Duration` → `TimeInterval`** conversion via `.components`.
- **`@unchecked Sendable`** for a wrapper over the thread-safe `UserDefaults`.

## Flag Evaluation Flow (Phase 2)

```
App launch
   → FlagKit.initialize(config:)
   → FlagKitManager.initialize
        → DefaultFlagRepository.loadCachedFlags()
             → FlagStore.fetchAll()  (SwiftData, own container)
             → map FlagEntity → FeatureFlag(source: .cache)
        → FlagSnapshotStore.replaceAll(cached)

FlagKit.getInt("feed_page_size", default: 20)
   → FlagSnapshotStore.intValue(for:)     // now possibly populated from cache
   → cached value, else caller's default (20)
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Public/CacheStatus.swift` | Public cache-freshness enum. |
| `.../Internal/FlagEntity.swift` | SwiftData `@Model` for a cached flag. |
| `.../Internal/FlagStore.swift` | `@ModelActor` CRUD store + container factory. |
| `.../Internal/CachePolicy.swift` | Pure status computation + `Duration.seconds`. |
| `.../Internal/MetadataStore.swift` | Last-refresh timestamp behind a protocol. |
| `.../Internal/FlagRepository.swift` | Repository protocol + cache-only default impl. |
| `.../Internal/Mappers.swift` | `FeatureFlag` ↔ `FlagEntity` mapping + `withSource`. |
| `Tests/FlagKitTests/CacheLayerTests.swift` | Phase 2 tests (15). |

## Important Types Added

| Type | Kind | Responsibility | Why it lives in this layer |
|------|------|----------------|----------------------------|
| `CacheStatus` | `enum` (public) | Freshness vocabulary. | Public — surfaced to host/dashboard. |
| `FlagEntity` | `@Model class` | Persistence representation. | Storage detail; never leaves the store. |
| `FlagStore` | `@ModelActor` | Serialized SwiftData CRUD. | Owns the context; isolates non-`Sendable` entities. |
| `CachePolicy` | `struct` | Age → status. | Pure domain rule, independent of storage. |
| `MetadataStore` / `UserDefaultsMetadataStore` | `protocol` / `class` | Last-refresh time. | Lightweight metadata, kept out of SwiftData. |
| `FlagRepository` / `DefaultFlagRepository` | `protocol` / `class` | Fetch/cache/serve/clear. | The seam the manager depends on. |

## Folder Structure Changes

No new folders — the new types slot into the existing `Public/` and `Internal/` groups.

## Interview Notes

- **Q: Why `@ModelActor` instead of using a `ModelContext` directly?**
  `ModelContext` isn't `Sendable` and SwiftData access must be serialized. `@ModelActor`
  generates an actor that owns the context; mapping to `FeatureFlag` before returning ensures
  no non-`Sendable` `@Model` escapes.
- **Q: How do you make cache-status tests deterministic without waiting real time?**
  `CachePolicy.status` takes `now` as a parameter and holds no clock of its own, so tests pass
  synthetic dates to assert every fresh/stale/expired boundary.
- **Q: Why keep the last-refresh timestamp in UserDefaults instead of SwiftData?**
  It's a single lightweight scalar; a whole managed entity would be overkill. The conventions
  put lightweight metadata in a UserDefaults-backed store behind a protocol.
- **Q: What guarantees a bad cache never crashes the host?**
  The repository catches all storage errors and returns empty/no-op; the public reads then
  fall back to the caller's default. Errors never cross the SDK boundary.
- **Q: How does the SDK avoid clashing with the host app's SwiftData store?**
  It builds its own `ModelContainer` with a named store URL and its own schema (`FlagEntity`).

## Learning Checklist

- ✅ Persist model data with SwiftData and a custom container
- ✅ Use `@ModelActor` for concurrency-safe storage
- ✅ Design a repository seam over a data source
- ✅ Model and test a cache-freshness policy
- ✅ Hydrate a read cache at startup for offline-first reads
- □ Fetch from a (fake) remote and cache the result (Phase 3)
- □ Offline fallback across remote failures (Phase 3)

## Future Improvements

- Phase 3 adds `RemoteConfigService` + `FakeRemoteConfigService` and wires `refresh()` to
  fetch → cache → hydrate, using `cacheStatus` to decide when a refresh is recommended.
- The entity is ready to carry rollout percentage and targeting rules once Phase 4 needs them.
- A future improvement could batch large flag sets or add a schema-migration plan for the
  entity as fields grow.
