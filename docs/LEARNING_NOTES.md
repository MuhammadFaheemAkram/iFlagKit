# Learning Notes

Every iOS/Swift and SDK concept FlagKit demonstrates, in one place. Per-phase context is in the
`PHASE_X_SUMMARY.md` docs; this is the consolidated map.

## Swift language & concurrency

- **Swift 6 language mode / strict concurrency** — the package builds in `.v6`; all shared state
  is either actor-isolated or lock-guarded.
- **`Sendable`** — value types crossing concurrency domains (`FlagKitConfig`, `FeatureFlag`,
  `FlagRecord`, `TargetingRule`, `EvaluationContext`) are `Sendable`; `@unchecked Sendable` is
  used deliberately for lock-guarded classes over thread-safe primitives (`UserDefaults`).
- **Actors** — `FlagKitManager` serializes coordination; `FlagStore` is a `@ModelActor`.
- **`OSAllocatedUnfairLock`** — synchronous, thread-safe shared state for the read path
  (`FlagSnapshotStore`, `ContextBox`, monitor `currentValue`) — enabling *non-async* reads under
  strict concurrency.
- **`async`/`await`, `Task`, cancellation** — refresh chain; a stored cancellable `Task` observes
  the network stream.
- **`AsyncStream`** (`makeStream(bufferingPolicy:)`) — bridging `NWPathMonitor`'s callback to an
  async sequence; buffering newest so late consumers see current state.
- **`Duration`** — time configuration, converted to `TimeInterval` via `.components`.
- **Overflow operators** (`&*`, `&^`) — FNV-1a hashing.
- **Caseless `enum` as namespace** — the `FlagKit` facade.
- **`@autoclosure`** — debug logging that avoids building strings when disabled.

## Frameworks

- **SwiftData** — `@Model`, `@Attribute(.unique)`, `FetchDescriptor` + `#Predicate`,
  `ModelConfiguration` (on-disk named store vs `isStoredInMemoryOnly`), `@ModelActor`,
  `modelContext.delete(model:)`; storing a Codable array as `Data`.
- **Swift Package Manager** — a local package linked into an app target
  (`XCLocalSwiftPackageReference`); bundled resources via `.process` + `Bundle.module`;
  `swiftLanguageMode`.
- **`os.Logger`** — privacy-annotated interpolation, gated behind a debug flag.
- **Network framework** — `NWPathMonitor`, path status, monitor lifecycle.
- **Foundation** — `Codable`, `JSONDecoder`/`Encoder`, `Locale`, `Bundle`, `UserDefaults`.
- **SwiftUI + Observation** — `@Observable`, `@Bindable`, `@State`, `NavigationStack`, `List`,
  `LabeledContent`, `ContentUnavailableView`, `Toggle`/`TextField` bindings, `.task`.
- **Swift Testing** — `@Suite`, `@Test`, `#expect`, `await #expect(throws:)`, `@Test(arguments:)`.

## Architecture & design patterns

- **Facade** — one small public namespace over a multi-component runtime.
- **Snapshot / coordinator split** — synchronous lock-guarded reads vs actor-serialized writes.
- **Repository pattern** — a protocol seam hiding cache + remote sources.
- **Protocol-based DI** — `FlagRepository`, `RemoteConfigService`, `MetadataStore`,
  `NetworkMonitor` all injectable; fakes for tests/demo.
- **Layered models + mappers** — DTO → entity → domain (`FlagRecord`) → public (`FeatureFlag` /
  `FlagDetails`).
- **Pure evaluation core** — `CachePolicy`, `RolloutEvaluator`, `TargetingEvaluator`,
  `FlagEvaluator` are side-effect-free and trivially testable.
- **Strategy via composition** — the combined `FlagEvaluator` composes rollout + targeting.

## SDK-specific concepts

- **Offline-first** — hydrate cache before network; reads never throw/block; failure falls back
  to cache then default.
- **Write-through caching** — persist before serving so nothing acted-upon is lost.
- **Source provenance** — every value records `default`/`cache`/`remote`.
- **Cache freshness policy** — `fresh`/`stale`/`expired`/`empty` from age vs config.
- **Deterministic percentage rollout** — stable FNV-1a hash → bucket; monotonic `bucket <
  percentage`.
- **Targeting** — AND-combined rules over a context (country / appVersion / userId; version-aware).
- **Own persistence container** — never collide with the host app.
- **Minimal public API** — introspection via purpose-built read models, not by widening core types.

## Tooling / project

- **Xcode target vs Swift module vs scheme** — app target/module renamed `SampleApp` to avoid a
  `FlagKit.build` collision with the package; shared scheme committed.
- **pbxproj editing** — linking a local package, renaming a target, adjusting deployment target.
- **GitHub Actions CI** — `swift test` + `xcodebuild` on macOS runners.
