# Phase 1 Summary — SDK Foundation

## Phase Goal

Stand up the skeleton of **FlagKit** as a reusable SDK — not an app. That means a **local
Swift Package** with a minimal, clean public API and a **sample app** that links it and can
call every public entry point. Everything else (storage, remote config, rollouts, targeting,
dashboard) is deliberately deferred; this phase only proves the *shape* of the SDK and the
build wiring so later phases have a stable foundation to grow into.

Where it fits in iOS architecture: this establishes the **module boundary**. The SDK is its
own compilation unit with a tiny public surface and everything else `internal`, which is how
real SDKs (Firebase, LaunchDarkly, Statsig) enforce encapsulation.

## What Was Implemented

- **Local Swift Package** `Packages/FlagKit` (Swift 6 language mode, iOS 17 / macOS 14).
- **Public API skeleton** on the `FlagKit` facade: `initialize`, `isEnabled` (+ per-user
  overload), `getString` / `getInt` / `getDouble` / `getValue`, `refresh`, `clearCache`,
  `shutdown`, plus `flag(for:)` / `allFlags()` for introspection. Reads resolve against an
  empty snapshot, so each returns the caller's default.
- **Public models**: `FlagKitConfig`, `FeatureFlag`, `FlagType`, `FlagSource`.
- **Internal foundation**: `FlagSnapshotStore` (synchronous, lock-guarded, `Sendable`),
  `FlagKitManager` (`actor`, holds config + coordination hooks), `FlagKitLogger`
  (os.Logger gated on `debugMode`).
- **Sample app wiring**: `FlagKitApp` initializes the SDK at launch; `ContentView` is a
  placeholder debug dashboard reading sample flags and calling refresh/clear.
- **Config change**: the app target's Swift module is renamed to `SampleApp` (via
  `PRODUCT_MODULE_NAME`) so it can `import FlagKit` without a name clash; the app source
  folder is `SampleApp/`; the package is linked as a local SPM dependency.
- **Docs**: this summary + a full README.

## iOS / Swift Concepts Demonstrated

- **Local Swift Package** as a dependency of an Xcode app target (`XCLocalSwiftPackageReference`).
- **Module boundaries & access control** — `public` surface vs `internal` implementation.
- **`Sendable` value types** (`FlagKitConfig`, `FeatureFlag`, the enums) crossing concurrency domains.
- **Actors** (`FlagKitManager`) for ordered, mutating coordination.
- **Synchronous thread-safe state** with `OSAllocatedUnfairLock` — enabling non-blocking,
  non-`async` reads that still play by Swift 6 strict-concurrency rules.
- **`os.Logger`** with privacy-annotated interpolation, gated behind a debug flag.
- **`Duration`** for time configuration.
- **Swift Testing** (`@Suite`, `@Test`, `#expect`).
- **SwiftUI** `NavigationStack`, `List`, `ContentUnavailableView`, `@State`, `.toolbar`.

## SDK Concepts

- **Facade pattern** — a single `FlagKit` namespace hides a multi-component runtime.
- **Snapshot vs coordinator split** — fast synchronous reads from an in-memory snapshot,
  ordered async writes through an actor. This is the core structural decision the SDK is built on.
- **Default-fallback evaluation** — the read contract that guarantees reads never throw.

## Flag Evaluation Flow (Phase 1)

```
FlagKit.getInt("feed_page_size", default: 20)
   → FlagSnapshotStore.intValue(for:)   // snapshot is empty in Phase 1
   → nil
   → caller's default (20)
```

Later phases insert cache and remote layers *before* the default is reached.

## Important Files Added

| Path | Purpose |
|------|---------|
| `Packages/FlagKit/Package.swift` | Package manifest (product, target, test target, Swift 6). |
| `Packages/FlagKit/Sources/FlagKit/FlagKit.swift` | Public facade — the entire developer API. |
| `.../Public/FlagKitConfig.swift` | SDK configuration value type. |
| `.../Public/FeatureFlag.swift` | `FeatureFlag`, `FlagType`, `FlagSource`. |
| `.../Internal/FlagSnapshotStore.swift` | Synchronous, lock-guarded in-memory flag snapshot. |
| `.../Internal/FlagKitManager.swift` | Actor coordinating config + (future) refresh/cache. |
| `.../Internal/FlagKitLogger.swift` | Debug-gated os.Logger wrapper. |
| `Packages/FlagKit/Tests/FlagKitTests/FlagKitTests.swift` | Phase 1 smoke tests (11 tests). |
| `SampleApp/FlagKitApp.swift` | App entry point; initializes the SDK. |
| `SampleApp/ContentView.swift` | Placeholder debug dashboard. |
| `README.md`, `docs/PHASE_1_SUMMARY.md` | Documentation. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives here |
|------|------|----------------|-------------------|
| `FlagKit` | `enum` (namespace) | Public facade / developer API. | Only entry point; keeps the surface minimal. |
| `FlagKitConfig` | `struct` | Bootstrapping configuration. | Public, `Sendable` — crosses into the actor. |
| `FeatureFlag` | `struct` | Resolved flag record. | Public read model handed to callers & dashboard. |
| `FlagType` / `FlagSource` | `enum` | Value type & provenance. | Public vocabulary for evaluation. |
| `FlagSnapshotStore` | `final class` (`Sendable`) | Synchronous flag reads/writes. | Internal — enables non-async reads. |
| `FlagKitManager` | `actor` | Config + async coordination. | Internal — serializes mutating work. |
| `FlagKitLogger` | `struct` | Debug logging. | Internal implementation detail. |

## Folder Structure Changes

- New `Packages/FlagKit/` (SDK package with `Sources/FlagKit/{Public,Internal}` and `Tests`).
- App source folder renamed `FlagKit/` → `SampleApp/`.
- New `docs/` folder.

## Interview Notes

- **Q: Why is the app's module named `SampleApp` but the target `FlagKit`?**
  A module can't `import` a module of its own name. Renaming the Swift module (not the target
  or scheme) avoids the clash while keeping the runnable scheme named FlagKit.
- **Q: Why can flag reads be synchronous if coordination is on an actor?**
  Reads observe a lock-guarded in-memory snapshot (`OSAllocatedUnfairLock`), so they don't
  need to hop onto the actor. Writes go through the actor; the snapshot is the fast read path.
- **Q: Why `enum` for the facade instead of a singleton class?**
  A caseless `enum` can't be instantiated — it's the idiomatic Swift namespace for static-only APIs.
- **Q: What makes this "offline-first" even in Phase 1?**
  The read contract already guarantees a value (falls back to default) and never throws or
  blocks on the network — the property later phases preserve when they add cache/remote.

## Learning Checklist

- ✅ Create and link a local Swift Package to an Xcode app target
- ✅ Design a minimal public API with a facade
- ✅ Enforce `public` / `internal` boundaries
- ✅ Use an `actor` for coordination and a lock for synchronous shared state
- ✅ Write Swift Testing suites
- □ SwiftData-backed persistence (Phase 2)
- □ Remote config + offline fallback (Phase 3)
- □ Deterministic rollouts + targeting (Phase 4)

## Future Improvements

- Phase 2 replaces the empty snapshot with a **SwiftData-backed cache** and a `FlagRepository`.
- Phase 3 adds the **remote pipeline** and wires `refresh()` to actually populate the snapshot.
- The per-user `isEnabled(_:userId:)` overload gets real **rollout bucketing** in Phase 4.
- `clearCache()` / `shutdown()` will also clear persistent storage once it exists.
