# Phase 5 Summary — Dashboard + SDK Features

## Phase Goal

Make everything the previous phases built **observable and controllable**, and add the last
runtime feature: connectivity awareness. Concretely: a `NetworkMonitor` abstraction that gates
refresh and drives offline behavior, SDK statistics, public introspection of rollout/targeting,
and a real debug dashboard in the sample app that surfaces all of it.

Where it fits: this is the **operability layer**. The SDK was already correct; this phase makes
its state legible (stats, per-flag details) and its offline behavior demonstrable (network toggle).

## What Was Implemented

- **`NetworkMonitor`** (public) — `var isOnline: AsyncStream<Bool>` + `var currentValue: Bool`.
  Real `NWNetworkMonitor` (backed by `NWPathMonitor`) and controllable `FakeNetworkMonitor`.
- **Network integration** — `initialize(config:networkMonitor:)`; manual `refresh()` is gated on
  `currentValue` (offline serves cache), and the manager **auto-refreshes on offline→online**.
- **SDK statistics** — `FlagKitStats` (flag count, counts by `FlagSource`, cache status, last
  refresh, connectivity, initialized) via `FlagKit.stats()`.
- **Flag introspection** — `FlagDetails` (public) exposing rollout percentage + targeting rules
  without leaking the internal `FlagRecord`; `FlagKit.allDetails()` / `details(for:)`.
- **Rollout visibility** — `FlagKit.rolloutBucket(key:userId:)` so the dashboard shows *why* a
  user is in/out of a rollout.
- **Debug dashboard** (`SampleApp`) — SDK stats, a working online/offline toggle, a live rollout
  tester (userId → enabled + bucket), and every flag with value/type/source/rollout/targeting.
  Backed by an `@Observable` `DemoModel` that owns the injected `FakeNetworkMonitor`.
- **`FlagSource: Hashable`** (to key the stats source-count dictionary).
- **Tests** — 7 new (61 total): fake monitor toggle + stream, refresh gating (online publishes /
  offline skips), stats after refresh / empty, and the `FlagDetails` projection.
- **Verified in the simulator** — 8 flags load from remote, cache shows *fresh*, sources
  `remote: 8`, and per-flag rollout/targeting badges render (screenshots in Phase 6 `SCREENSHOTS.md`).

## SDK Concepts

- **Connectivity as a seam** — a protocol with a real and a fake implementation; the fake makes
  offline behavior demonstrable and testable, the real one ships in the app.
- **Sync gate + async signal** — `currentValue` gives a deterministic refresh gate while the
  `AsyncStream` drives reactive auto-refresh on reconnect.
- **Diagnostics without leaking internals** — `FlagKitStats` / `FlagDetails` are purpose-built
  public read models; the rich `FlagRecord` stays internal.

## iOS / Swift Concepts Demonstrated

- **`Network` framework** — `NWPathMonitor`, path status, monitor lifecycle.
- **`AsyncStream.makeStream(bufferingPolicy:)`** — bridging a callback API to an async sequence,
  buffering the newest value so a late consumer still sees current state.
- **Observing an `AsyncStream` inside an actor** via a stored, cancellable `Task`.
- **`@Observable` + `@Bindable`** — a MainActor view model driving a SwiftUI dashboard, two-way
  binding a `Toggle`/`TextField`.
- **`OSAllocatedUnfairLock`** for the monitor's synchronously-readable current value.

## Flag Evaluation Flow (Phase 5 — with connectivity)

```
Dashboard toggles Online → FakeNetworkMonitor.setOnline(true)
   → manager observes isOnline stream → (offline→online) auto-refresh
   → repository.refresh() → snapshot.replaceRecords(remote)

Dashboard toggles Offline → setOnline(false)
   → FlagKit.refresh() gated by manager.isOnline (currentValue == false)
   → skipped; snapshot keeps serving cached flags

FlagKit.stats() → manager aggregates snapshot + cache + connectivity → FlagKitStats
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Public/NetworkMonitor.swift` | Protocol + real (`NWNetworkMonitor`) + fake monitors. |
| `.../Public/FlagKitStats.swift` | Aggregated runtime diagnostics. |
| `.../Public/FlagDetails.swift` | Public flag + rollout/targeting projection. |
| `SampleApp/DemoModel.swift` | `@Observable` dashboard model owning the demo monitor. |
| `Tests/FlagKitTests/DashboardStatsTests.swift` | Phase 5 tests (7). |

## Important Types Added

| Type | Kind | Responsibility | Why it lives here |
|------|------|----------------|-------------------|
| `NetworkMonitor` | `protocol` (public) | Connectivity signal + current state. | Seam for real vs fake. |
| `NWNetworkMonitor` / `FakeNetworkMonitor` | `final class` | Real / controllable monitors. | Ship real; toggle fake in demo/tests. |
| `FlagKitStats` | `struct` (public) | Runtime snapshot. | Diagnostics read model. |
| `FlagDetails` | `struct` (public) | Flag + rollout + targeting. | Dashboard introspection without leaking internals. |
| `DemoModel` | `@Observable class` (app) | Dashboard state + demo monitor. | App layer, not SDK. |

## Folder Structure Changes

None — new SDK types slot into `Public/`; `DemoModel.swift` joins the `SampleApp` target.

## Interview Notes

- **Q: Why both `isOnline` (stream) and `currentValue` (sync) on `NetworkMonitor`?**
  The stream drives reactive behavior (auto-refresh on reconnect); the sync value gives a
  deterministic gate for a one-shot `refresh()` without awaiting the next stream element (which
  also makes the gate testable without timing races).
- **Q: How does the demo toggle actually change SDK behavior?**
  The app injects a `FakeNetworkMonitor` at `initialize`; toggling it flips `currentValue`, which
  the manager's `refresh()` gate reads, and yields on the stream, which triggers auto-refresh.
- **Q: Why expose `FlagDetails` instead of adding fields to `FeatureFlag`?**
  `FeatureFlag` is the minimal resolved-value type; rollout/targeting are evaluation metadata.
  `FlagDetails` is an explicit, separate introspection model, keeping the everyday API small.
- **Q: Why buffer the newest value on the stream?**
  So a consumer that starts observing after a change still receives the current connectivity
  state rather than waiting for the next transition.
- **Q: Where does the network observation task live and how is it cleaned up?**
  In the `FlagKitManager` actor as a stored `Task`, cancelled in `shutdown()`.

## Learning Checklist

- ✅ Abstract connectivity behind a protocol with real + fake implementations
- ✅ Gate refresh on connectivity and auto-refresh on reconnect
- ✅ Expose SDK statistics and per-flag introspection
- ✅ Build an `@Observable`-driven SwiftUI debug dashboard
- ✅ Verify the whole SDK live in the simulator
- □ Finalize docs (`SDK_DESIGN`, `ROLLOUTS`, …) and CI (Phase 6)

## Future Improvements

- Auto-refresh on the configured `refreshInterval` (and optional `BGTaskScheduler`) can build on
  the same manager plumbing.
- The dashboard could add per-flag override toggles and an event/audit log of evaluations.
- `NWNetworkMonitor` could distinguish expensive/constrained paths for data-saver behavior.
