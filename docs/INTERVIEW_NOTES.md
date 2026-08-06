# Interview Notes

Q&A tailored to FlagKit — the kind of questions this project's design invites, with concise
answers. Grouped by theme.

## Concurrency

**Q: How can flag reads be synchronous if all coordination happens on an actor?**
Reads observe a lock-guarded (`OSAllocatedUnfairLock`), `Sendable` in-memory snapshot
(`FlagSnapshotStore`) plus a `ContextBox` for the evaluation context. The actor
(`FlagKitManager`) only *writes* the snapshot; it's never on the read path. So reads are
synchronous and concurrency-safe at the same time.

**Q: Why `OSAllocatedUnfairLock` instead of an actor for the snapshot?**
An actor would force reads to be `async`. The public API is deliberately synchronous
(`isEnabled` returns `Bool`), so the read path uses a fast lock; ordered mutation uses the actor.

**Q: How do you use SwiftData safely off the main actor in Swift 6?**
`FlagStore` is a `@ModelActor`, which owns its own `ModelContext`. Every method maps `@Model`
entities to `Sendable` value types before returning, so non-`Sendable` `FlagEntity` never escapes
the actor.

## SDK design

**Q: Why keep the public API so small, and how do you expose rich data for the dashboard?**
A small surface is easier to learn and to keep stable. Rich data is exposed through purpose-built
read models — `FlagDetails` (rollout/targeting) and `FlagKitStats` — instead of widening the core
`FeatureFlag` value type or leaking the internal `FlagRecord`.

**Q: Why a facade as a caseless `enum`?**
It can't be instantiated and needs no shared instance — the idiomatic Swift namespace for a
static-only API.

**Q: How would you replace the fake backend with a real one?**
Implement `RemoteConfigService` with `URLSession` and inject it where `FakeRemoteConfigService` is
constructed. Nothing else changes, because the repository depends on the protocol.

## Offline-first & caching

**Q: What guarantees a read never fails?**
Reads resolve `remote/cache → default` against an in-memory snapshot and never touch the network.
Remote/storage errors are caught at the repository boundary and turned into empty/no-op results;
`refresh()` is non-throwing.

**Q: Why persist before publishing on refresh?**
Write-through: if a value is going to be served (and possibly acted on), it should already be
durable. A crash right after fetch can't lose it, and the next launch hydrates from it.

**Q: What do `stale`/`expired` mean — do they stop flags being served?**
No. They're *recommendations* to refresh. Even expired caches are served (old data beats no data);
`CacheStatus` just informs refresh decisions and the dashboard.

**Q: How do you test time-based cache transitions without waiting?**
`CachePolicy.status(flagCount:lastRefresh:now:)` is pure and takes `now`, so tests assert every
fresh/stale/expired boundary with synthetic dates.

## Rollouts

**Q: Why not use `Hasher` for rollout buckets?**
`Hasher` is randomly seeded per process, so a user would land in different buckets each launch.
FlagKit uses FNV-1a — deterministic everywhere.

**Q: Why `bucket < percentage` (strict `<`)?**
It makes rollouts monotonic: raising the percentage only adds users; nobody already included gets
flipped out mid-rollout.

**Q: Why hash `key + userId` rather than just `userId`?**
So buckets are independent per flag — a user isn't systematically in/out across every rollout.

**Q: What if there's no userId on a partial rollout?**
No stable identifier to bucket, so the flag falls back to its base value rather than guessing.
Partial rollouts are meaningful only with a userId.

## Targeting

**Q: How do multiple rules combine, and what about a missing attribute?**
AND — all rules must match; no rules matches unconditionally. A rule whose context attribute is
absent does not match (a context can't satisfy a condition it has no value for).

**Q: How is `appVersion >= "2.0"` evaluated?**
Dotted-version comparison component-by-component, missing components treated as `0`
(`"2.0" == "2.0.0"`), so `"2.1.3" ≥ "2.0"`.

## Project / tooling

**Q: Why is the app's module/target named `SampleApp` when the repo is FlagKit?**
A module can't import a module of its own name, and an app target named `FlagKit` collides with
the package target on `FlagKit.build` artifacts. Renaming the app target/module to `SampleApp`
fixes both; the SDK package stays `FlagKit` so hosts `import FlagKit`.

**Q: How does the SDK avoid clashing with the host app's SwiftData store?**
It builds its own `ModelContainer` with a named store (`FlagKitCache.store`) and its own schema
(`FlagEntity`).

**Q: How is the whole thing tested without a device or network?**
Swift Testing runs the package natively on macOS; fakes (`FakeRemoteConfigService`,
`FakeNetworkMonitor`) and an in-memory SwiftData container remove all external dependencies, and
injected `now`/payloads keep everything deterministic.
