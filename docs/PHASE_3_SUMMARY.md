# Phase 3 Summary — Remote Config Pipeline

## Phase Goal

Turn the cache from Phase 2 into a real **offline-first remote-config pipeline**. Until now
flags could only be hydrated from disk; this phase adds the *source* — a remote config service
behind a protocol — and wires `refresh()` end-to-end: **fetch → cache → publish to the read
snapshot**. Critically, it establishes the offline contract: a remote failure never throws to
the host and never disturbs the cached values already being served.

Where it fits: this completes the SDK's **data pipeline**. The evaluation order the whole SDK
promises — `remote (cached) → default` — is now genuinely exercised, and each read carries an
accurate `FlagSource`.

## What Was Implemented

- **`FlagDTO`** — the Codable wire model, kept separate from the persistence/domain types, with
  a `RemoteFlagsPayload` wrapper.
- **`RemoteConfigService` protocol + `FakeRemoteConfigService`** — bundled-JSON backend with
  simulated latency (`Task.sleep`), a default-off `shouldThrowError` toggle to simulate being
  offline, and an override-flags seam for deterministic tests. Structured so a real
  `URLSession` implementation could drop in unchanged.
- **Bundled resource** — `Resources/flags.json`, shipped via `.process("Resources")` and read
  through `Bundle.module`.
- **Repository refresh** — `FlagRepository.refresh()` fetches from remote, maps DTOs to
  `.remote`-sourced flags, persists them (cache-first, so a crash can't lose a served value),
  and returns them; it rethrows remote failures for the caller to handle.
- **Manager wiring** — `FlagKitManager.refresh()` publishes remote flags to the snapshot on
  success and, on failure, logs and leaves the hydrated cache in place. It never throws.
- **Typed evaluation + source tracking** — `isEnabled` / `getString` / `getInt` / `getDouble`
  now resolve live remote-or-cache values; every `FeatureFlag` reports whether it came from
  `.remote` or `.cache`.
- **Sample app** — the dashboard now fetches on Refresh, shows each flag's type and source, and
  recomputes resolved values live.
- **Tests** — 8 new (34 total): fake service (bundled decode / override / error), repository
  refresh success & failure-keeps-cache, and manager publish / typed-evaluation / offline
  fallback.

## SDK Concepts

- **Service seam over the network** — the repository depends on a `RemoteConfigService`
  protocol, so fake↔real is a swap, not a rewrite.
- **Offline-first refresh** — write-through caching plus "failure preserves cache" means reads
  are always answerable, online or off.
- **Source provenance** — resolved flags are stamped `.remote` when freshly fetched and
  `.cache` when read back from disk, making the evaluation path observable.
- **Layered models** — wire (`FlagDTO`) → persistence (`FlagEntity`) → domain (`FeatureFlag`),
  each with an explicit mapper.

## iOS / Swift Concepts Demonstrated

- **Bundled resources in SPM** (`.process`, `Bundle.module`) and `Codable` decoding.
- **Structured concurrency** — `async throws` across the service/repository/manager chain;
  `Task.sleep(for:)` for simulated latency.
- **Error modeling** — a small `RemoteConfigError` enum, caught at the repository boundary.
- **Swift Testing async error assertions** — `await #expect(throws:)`.
- **Sharing collaborators in tests** — one in-memory store passed to two repositories to model
  a seeded cache with a now-offline remote.

## Flag Evaluation Flow (Phase 3)

```
FlagKit.refresh()
   → FlagKitManager.refresh()
        → FlagRepository.refresh()
             → RemoteConfigService.fetchFlags()        // may throw
             → map FlagDTO → FeatureFlag(source: .remote)
             → cache(flags)  (persist + stamp last-refresh)
        → success: snapshot.replaceAll(remoteFlags)
        → failure: keep hydrated cache, log, do NOT throw

FlagKit.getString("home_theme", default: "classic")
   → snapshot value (remote or cache)  →  else default
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Internal/FlagDTO.swift` | Codable wire model + payload wrapper. |
| `.../Internal/RemoteConfigService.swift` | Service protocol, fake impl, error type. |
| `.../Resources/flags.json` | Bundled remote-config payload. |
| `Tests/FlagKitTests/RemotePipelineTests.swift` | Phase 3 tests (8). |

## Important Types Added

| Type | Kind | Responsibility | Why it lives here |
|------|------|----------------|-------------------|
| `FlagDTO` / `RemoteFlagsPayload` | `struct` (Codable) | Backend wire contract. | Isolates the SDK from backend shape changes. |
| `RemoteConfigService` | `protocol` | Fetch flags. | The network seam the repository depends on. |
| `FakeRemoteConfigService` | `final class` | Bundled-JSON backend + latency/error toggles. | Demo/testing stand-in for a real endpoint. |
| `RemoteConfigError` | `enum` | Recoverable remote failures. | Caught at the repository boundary. |

## Folder Structure Changes

- New `Sources/FlagKit/Resources/` (bundled `flags.json`).

## Interview Notes

- **Q: Why cache before returning from `refresh()`?**
  Write-through: once a value is going to be served, it should already be durable. Persisting
  first means a crash right after a fetch can't lose a value the app may have acted on.
- **Q: How is "offline-first" guaranteed if refresh can fail?**
  The repository rethrows, but the manager catches and leaves the previously hydrated snapshot
  untouched; the public `refresh()` is non-throwing. Reads always have cache-or-default to fall
  back to.
- **Q: Why separate `FlagDTO` from `FeatureFlag`?**
  The backend's JSON shape and the app-facing domain model change for different reasons. A
  dedicated DTO + mapper localizes backend changes to one file.
- **Q: How would you swap the fake for a real backend?**
  Implement `RemoteConfigService` with `URLSession` and inject it where `FakeRemoteConfigService`
  is constructed — no caller changes, since everything depends on the protocol.
- **Q: Why is the fake's latency configurable?**
  Production-like delay in the app (300 ms) makes the UI states real; `.zero` in tests keeps
  them fast and deterministic.

## Learning Checklist

- ✅ Model a network layer behind a protocol with a fake implementation
- ✅ Ship and decode bundled JSON resources in a Swift package
- ✅ Implement write-through caching with `async throws`
- ✅ Guarantee offline fallback and non-throwing reads
- ✅ Track and surface flag source (`remote` vs `cache`)
- □ Deterministic percentage rollouts via stable hashing (Phase 4)
- □ Targeting-rule evaluation (Phase 4)

## Future Improvements

- Phase 4 extends the DTO/entity with rollout percentage and targeting rules, and adds the
  `RolloutEvaluator` / `TargetingEvaluator` consulted during evaluation.
- Auto-refresh on the configured interval (and optional `BGTaskScheduler`) can build on this
  `refresh()` in Phase 5.
- A real `URLSessionRemoteConfigService` with ETag/If-Modified-Since support is a natural
  production follow-up.
