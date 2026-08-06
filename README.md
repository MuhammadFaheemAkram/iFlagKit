# FlagKit

A lightweight, **offline-first feature-flag & remote-config SDK** for iOS, delivered as a
local Swift Package. FlagKit is inspired by Firebase Remote Config, LaunchDarkly, Statsig,
and Unleash — reduced to a clean, well-architected core you can read end-to-end.

> **This is an SDK, not an app.** The `SampleApp` target exists only to demonstrate and
> debug the SDK.

<p align="center">
  <img src="docs/screenshots/01-dashboard.png" alt="FlagKit debug dashboard" width="30%" />
  <img src="docs/screenshots/02-flags.png" alt="Flags with rollout & targeting" width="30%" />
  <img src="docs/screenshots/03-offline.png" alt="Offline — cache still served" width="30%" />
</p>

<p align="center"><em>Debug dashboard · per-flag rollout & targeting · offline-first (cache still served).
More in <a href="docs/SCREENSHOTS.md">docs/SCREENSHOTS.md</a>.</em></p>

---

## Why feature flags?

Feature flags decouple **deploy** from **release**. You ship code dark, then turn it on for
some or all users at runtime — enabling staged rollouts, kill switches, A/B experiments, and
remote configuration without shipping a new build.

FlagKit focuses on the runtime-behavior side of that story:

- **Typed flags** — boolean, string, int, double (JSON planned).
- **Offline-first** — cached flags survive restarts; reads never throw and never block on the network.
- **Deterministic rollouts** — stable hashing of `key + userId` → the same user always gets the same result.
- **Targeting rules** — enable a flag only for matching contexts (country, app version, user-id suffix).
- **A debug dashboard** — inspect every flag's value, type, source, and cache status.

---

## Installation

FlagKit lives in this repo as a **local Swift Package** at [`Packages/FlagKit`](Packages/FlagKit).
The sample app already depends on it via a local package reference.

To use it in another project, add it as a package dependency (local path or, once published, a Git URL):

```swift
// Package.swift
dependencies: [
    .package(path: "../FlagKit/Packages/FlagKit")
]
```

Requirements: **iOS 17+**, **Swift 6**, **Xcode 16+** (developed against Xcode 26).

---

## Usage

```swift
import FlagKit

// Bootstrap once, early in app launch.
FlagKit.initialize(config: FlagKitConfig(apiKey: "demo_key", debugMode: true))

// Typed reads — each takes the caller's default as a fallback.
if FlagKit.isEnabled("new_home_screen") { /* show new UI */ }
let pageSize = FlagKit.getInt("feed_page_size", default: 20)
let theme    = FlagKit.getString("home_theme", default: "classic")
let discount = FlagKit.getDouble("discount_percentage", default: 0.0)
let raw      = FlagKit.getValue("home_config")            // raw string, or nil

// Deterministic per-user rollout (Phase 4):
if FlagKit.isEnabled("new_checkout", userId: "user_123") { /* ... */ }

// Lifecycle
await FlagKit.refresh()   // pull latest from remote (Phase 3)
FlagKit.clearCache()
FlagKit.shutdown()
```

### Evaluation order

```
remote (cached) value  →  else the default passed by the caller
```

Every read records the resolved `FlagSource` (`default` / `cache` / `remote`) so behavior is
observable in the debug dashboard.

### Rollouts & targeting

`isEnabled` combines three gates — **base value AND targeting AND rollout**:

```swift
// Set the context targeting rules evaluate against (auto-derived at init; override anytime).
FlagKit.setContext(EvaluationContext(country: "PK", appVersion: "2.1"))

// Deterministic percentage rollout: the same key + userId always resolves the same way.
if FlagKit.isEnabled("new_checkout", userId: "user_123") { /* in the 50% bucket? */ }
```

- **Rollout** — a stable FNV-1a hash of `key + userId` maps the user to a bucket `0…99`;
  they're included when `bucket < rolloutPercentage`. Raising a rollout only ever *adds* users.
- **Targeting** — a flag can carry `TargetingRule`s (`country == "PK"`, `appVersion >= "2.0"`,
  `userId` suffix, …) combined with AND. Value getters (`getInt` etc.) are not gated — only on/off.

---

## Debug dashboard

The `SampleApp` scheme is a live debug dashboard over the SDK:

- **SDK stats** — `FlagKit.stats()`: flag count, counts by source, cache status, last refresh, connectivity.
- **Network toggle** — flips a `FakeNetworkMonitor` injected into the SDK. Offline makes
  `refresh()` serve the cache; back online auto-refreshes.
- **Rollout tester** — enter a `userId` and watch `isEnabled("new_checkout", userId:)` and the
  deterministic bucket update live.
- **Flags** — every flag with value, type, `FlagSource`, rollout percentage, and targeting rules.

Connectivity is abstracted behind `NetworkMonitor` (`var isOnline: AsyncStream<Bool>` +
`currentValue`); the SDK ships a real `NWPathMonitor`-backed monitor and the controllable fake.

---

## Architecture

```
Public API (FlagKit facade)
   → FlagKitManager (actor)        // config, coordination, refresh
   → FlagRepository                // fetch / cache / serve / stale-check      ✅ Phase 2
   → SwiftData / local cache       // survives restarts                        ✅ Phase 2
   → RolloutEvaluator              // stable hashing                           ✅ Phase 4
   → TargetingEvaluator            // rule matching                            ✅ Phase 4
   → RemoteConfigService (fake)    // bundled flags + simulated latency        ✅ Phase 3
```

Public flag reads are **synchronous** and resolve against an in-memory
[`FlagSnapshotStore`](Packages/FlagKit/Sources/FlagKit/Internal/FlagSnapshotStore.swift)
(lock-guarded, `Sendable`). Async coordination — refresh, caching, evaluation — is funneled
through the `FlagKitManager` **actor**. This mirrors how production flag SDKs separate
fast reads from ordered writes.

### Offline-first data flow

```
Fake Remote Config API → Repository → SwiftData / local cache → FlagKit public API → Host app
```

Cached flags are used when offline; a remote failure never breaks a read — it falls back to
cache, then to the caller's default.

---

## Repository layout

```
FlagKit/                         (repo root)
├── Packages/FlagKit/            the SDK — local Swift Package
│   ├── Package.swift
│   ├── Sources/FlagKit/
│   │   ├── FlagKit.swift        public facade
│   │   ├── Public/              config, models, enums
│   │   └── Internal/            store, manager, logger (repo/cache/remote later)
│   └── Tests/FlagKitTests/
├── SampleApp/                   SwiftUI app that demonstrates & debugs the SDK
├── docs/                        design + learning docs
└── FlagKit.xcodeproj            builds the SampleApp, links the package
```

> The repo/package is named **FlagKit**; the app target and its Swift module are named
> **SampleApp** so the app can cleanly `import FlagKit` (a module can't import its own name),
> and so the app and package don't collide on build artifacts. The runnable scheme is **SampleApp**.

---

## Running

Open `FlagKit.xcodeproj`, select the **SampleApp** scheme and an iOS 17+ simulator, and run.

Package tests run natively without a simulator:

```bash
cd Packages/FlagKit && swift test
```

---

## Testing

Written with **Swift Testing** (`@Test` / `#expect`) — **61 tests** covering the public surface,
storage, cache policy, the remote pipeline, offline fallback, rollout determinism/distribution,
targeting, and the dashboard's stats/network layer. They run natively on macOS (no simulator).
CI ([`.github/workflows/ios-ci.yml`](.github/workflows/ios-ci.yml)) runs `swift test` and builds
the sample app. See [docs/TESTING.md](docs/TESTING.md).

---

## SwiftData → Core Data note

FlagKit's local cache uses **SwiftData** with the SDK's own model container (Phase 2), so it
never collides with a host app's store. SwiftData is a declarative layer over Core Data: a
`@Model` class maps to an `NSManagedObject` entity, the `ModelContainer` wraps an
`NSPersistentContainer`, and a `ModelContext` corresponds to an `NSManagedObjectContext`.
The equivalent Core Data setup would be a `.xcdatamodeld` with a `FlagEntity` and a
background context for writes.

---

## Roadmap

| Phase | Focus |
|------|-------|
| 1 ✅ | SDK foundation: package + app wiring, public API skeleton, models |
| 2 ✅ | Storage + cache layer (SwiftData, `FlagRepository`, cache policy) |
| 3 ✅ | Remote config pipeline, refresh, offline-first, typed evaluation |
| 4 ✅ | Rollouts (stable hashing) + targeting engine |
| 5 ✅ | Debug dashboard, SDK stats, network monitor |
| 6 ✅ | Documentation & CI |

Details and future ideas: [docs/ROADMAP.md](docs/ROADMAP.md).

---

## Documentation

- **Design & architecture**: [SDK_DESIGN](docs/SDK_DESIGN.md) · [ARCHITECTURE](docs/ARCHITECTURE.md)
- **Concepts**: [FEATURE_FLAGS](docs/FEATURE_FLAGS.md) · [ROLLOUTS](docs/ROLLOUTS.md) · [TARGETING](docs/TARGETING.md) · [CACHE_POLICY](docs/CACHE_POLICY.md)
- **Quality**: [TESTING](docs/TESTING.md) · [SCREENSHOTS](docs/SCREENSHOTS.md)
- **Learning**: [LEARNING_NOTES](docs/LEARNING_NOTES.md) · [INTERVIEW_NOTES](docs/INTERVIEW_NOTES.md) · per-phase `docs/PHASE_1_SUMMARY.md` … `PHASE_6_SUMMARY.md`
- **Project**: [ROADMAP](docs/ROADMAP.md) · [CONTRIBUTING](CONTRIBUTING.md) · [CHANGELOG](CHANGELOG.md) · [SECURITY](SECURITY.md) · [CODE_OF_CONDUCT](CODE_OF_CONDUCT.md)

---

## License

MIT — see [LICENSE](LICENSE).
