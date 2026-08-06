# Testing

FlagKit is tested with **Swift Testing** (`@Suite`, `@Test`, `#expect`, `await #expect(throws:)`).
The suite runs natively on macOS — **no simulator required**:

```bash
cd Packages/FlagKit && swift test
```

61 tests across 18 suites (as of Phase 6).

## Principles

- **Determinism.** Anything time- or network-dependent is made deterministic by injecting `now`
  (`CachePolicy.status(...:now:)`) and using fakes (`FakeRemoteConfigService`,
  `FakeNetworkMonitor`) with `latency: .zero` and explicit payloads.
- **Protocol seams.** Tests inject a repository into `FlagKitManager`, and collaborators
  (`FlagStore`, `MetadataStore`, `RemoteConfigService`, `NetworkMonitor`) into the repository —
  so a real device/network is never needed.
- **In-memory storage.** `FlagStoreFactory.makeContainer(inMemory: true)` gives each test an
  isolated SwiftData container.

## Coverage by area

| Area | What's verified | File |
|------|-----------------|------|
| Public surface | initialize/reads/defaults, models, snapshot store | `FlagKitTests.swift` |
| Storage (SwiftData) | save, update (upsert), read, read-by-key, clear | `CacheLayerTests.swift` |
| Cache policy | fresh / stale / expired / empty transitions | `CacheLayerTests.swift` |
| Repository | cache persists + stamps; loads as `.cache`; clear | `CacheLayerTests.swift` |
| Hydration | `initialize` loads cache into the snapshot | `CacheLayerTests.swift` |
| Remote pipeline | bundled decode, override, error toggle | `RemotePipelineTests.swift` |
| Refresh | success caches remote; failure keeps cache; never throws | `RemotePipelineTests.swift` |
| Offline-first | cached flags served while remote is down | `RemotePipelineTests.swift` |
| Rollout | determinism, 0/100 edges, monotonicity, distribution | `RolloutTargetingTests.swift` |
| Targeting | each operator, AND, version compare, missing attribute | `RolloutTargetingTests.swift` |
| Combined engine | base → targeting → rollout ordering & vetoes | `RolloutTargetingTests.swift` |
| Persistence | rollout %/targeting survive store round-trip & refresh | `RolloutTargetingTests.swift` |
| Network monitor | toggle + stream emission | `DashboardStatsTests.swift` |
| Network gating | online publishes / offline skips refresh | `DashboardStatsTests.swift` |
| Stats & details | counts by source, cache status, connectivity; projection | `DashboardStatsTests.swift` |

## Notable techniques

- **Distribution test.** 10,000 synthetic userIds per percentage (10/25/50/75%), asserting the
  included fraction is within ±3 points — checks the rollout hash is well-distributed, not just
  stable.
- **Monotonicity test.** For a fixed user, inclusion at percentage *p* implies inclusion at every
  *p′ ≥ p*.
- **Shared store across two repositories.** The offline-first test seeds a cache with a working
  remote, then points a *failing* remote at the same store to prove the cache is still served.
- **Parameterized tests.** `@Test(arguments:)` drives the distribution and version-compare cases.

## CI

[`.github/workflows/ios-ci.yml`](../.github/workflows/ios-ci.yml) runs two jobs on `macos-15`:
`swift test` for the package, and `xcodebuild … clean build` for the **SampleApp** scheme.
