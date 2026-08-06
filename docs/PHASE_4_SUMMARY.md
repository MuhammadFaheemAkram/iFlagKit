# Phase 4 Summary — Rollouts + Targeting

## Phase Goal

Add the two mechanisms that make a flag SDK more than an on/off switch: **deterministic
percentage rollouts** (staged release to a stable fraction of users) and **targeting rules**
(enable only for matching contexts). Together with the base value they form a single
evaluation engine. The hard requirement is *determinism* — the same user must always get the
same answer, across launches and devices — which rules out Swift's randomly-seeded `Hasher`.

Where it fits: this is the **evaluation layer**. The pipeline already delivers values; this
phase decides, per user and context, whether a feature is actually on.

## What Was Implemented

- **Stable hashing** (`Hashing`, FNV-1a) → a process-independent bucket `0…99` from `key + userId`.
- **`RolloutEvaluator`** — `bucket < percentage` inclusion; monotonic (raising a rollout only
  adds users); `0%`/`100%` edges handled.
- **`TargetingRule`** (public, `Codable`) + **`TargetingEvaluator`** — attributes
  (`country`/`appVersion`/`userId`), operators (`equals`, `notEquals`, `hasPrefix`/`hasSuffix`,
  `contains`, `greaterThanOrEqual`/`lessThanOrEqual` with dotted-version comparison); rules AND together.
- **`FlagEvaluator`** — combined engine: base value → targeting → rollout, with a documented
  "partial rollout needs a userId" fallback.
- **`EvaluationContext`** (public) + `FlagKit.setContext(_:)` / `setUserId(_:)`, auto-derived
  from locale + app version at `initialize`.
- **`FlagRecord`** — internal rich flag (public `FeatureFlag` + rollout % + targeting rules)
  threaded through remote → store → snapshot; the public value type stays minimal.
- **Pipeline/schema extensions** — `FlagDTO` and `FlagEntity` gained rollout %/targeting
  (persisted as JSON `Data`); bundled `flags.json` now demonstrates a 50% rollout and two
  targeted flags.
- **Facade evaluation** — `isEnabled` / `isEnabled(userId:)` now run through the engine on the
  synchronous read path, using a lock-guarded `ContextBox`.
- **Project fix** — renamed the app **target** to `SampleApp` (module already was), resolving a
  `FlagKit.build` artifact collision with the package target; added a shared `SampleApp` scheme.
- **Tests** — 20 new (54 total): rollout determinism + distribution (10/25/50/75%), targeting
  per operator + AND + version compare, the combined engine, and rollout/targeting persistence.

## SDK Concepts

- **Deterministic bucketing** — why a stable hash (FNV-1a) is required, and why `bucket <
  percentage` makes rollouts monotonic.
- **Layered evaluation** — base value, targeting, and rollout as independent, composable gates.
- **Rich internal model vs minimal public model** — `FlagRecord` carries evaluation metadata
  the public `FeatureFlag` never exposes.
- **Context-driven targeting** — evaluation depends on ambient context, defaulted but overridable.

## iOS / Swift Concepts Demonstrated

- **FNV-1a hashing** over `String.utf8` with `&*` / `&^` overflow operators.
- **`Codable` enums** for a wire-friendly rule model; storing Codable arrays as `Data` in SwiftData.
- **Synchronous shared state** with `OSAllocatedUnfairLock` (the context box), mirroring the snapshot.
- **Swift Testing parameterized tests** (`arguments:`) for distribution and version-compare cases.
- **Xcode target vs module vs scheme** — resolving a build-artifact name collision by renaming a target.

## Flag Evaluation Flow (Phase 4)

```
FlagKit.isEnabled("new_checkout", userId: "user_123")
   → snapshot.record(for:)                     // FlagRecord: value + rollout% + rules
   → FlagEvaluator.isEnabled(record, context)
        1. base value truthy?           no → false
        2. targeting rules all match?   no → false
        3. rollout: bucket(key+userId) < rolloutPercentage?
   → Bool
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Public/TargetingRule.swift` | Public, Codable targeting condition. |
| `.../Public/EvaluationContext.swift` | Public targeting/rollout context + default builder. |
| `.../Internal/FlagRecord.swift` | Rich internal flag (value + rollout + targeting). |
| `.../Internal/Hashing.swift` | Stable FNV-1a hashing + bucketing. |
| `.../Internal/RolloutEvaluator.swift` | Percentage-rollout inclusion. |
| `.../Internal/TargetingEvaluator.swift` | Rule matching + version comparison. |
| `.../Internal/FlagEvaluator.swift` | Combined base/targeting/rollout engine. |
| `.../Internal/ContextBox.swift` | Synchronous, thread-safe context holder. |
| `Tests/FlagKitTests/RolloutTargetingTests.swift` | Phase 4 tests (20). |
| `FlagKit.xcodeproj/.../SampleApp.xcscheme` | Shared scheme for the renamed target. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives here |
|------|------|----------------|-------------------|
| `TargetingRule` | `struct` (public, Codable) | One targeting condition. | Public model; carried on the wire. |
| `EvaluationContext` | `struct` (public) | Attributes evaluation runs against. | Public; set by the host. |
| `FlagRecord` | `struct` (internal) | Value + evaluation metadata. | Threads rollout/targeting through the pipeline. |
| `Hashing` | `enum` | Stable hash + bucket. | Determinism primitive. |
| `RolloutEvaluator` / `TargetingEvaluator` / `FlagEvaluator` | `struct` | Pure decision logic. | Testable, side-effect-free engine. |
| `ContextBox` | `final class` (Sendable) | Sync context storage. | Fast read path for targeting. |

## Folder Structure Changes

No new folders — new types slot into `Public/` and `Internal/`.

## Interview Notes

- **Q: Why not use Swift's `Hasher` for rollout buckets?**
  `Hasher` is seeded randomly per process, so the same user would land in different buckets on
  each launch. FNV-1a is deterministic everywhere, which is exactly what a stable rollout needs.
- **Q: Why include a user when `bucket < percentage` rather than `<=` or a modulo band?**
  Strict `<` makes rollouts monotonic: increasing the percentage only ever adds users and never
  flips an already-included user out — critical for a smooth staged rollout.
- **Q: How do targeting and rollout combine?**
  As independent AND gates after the base value: the value must be truthy, all targeting rules
  must match the context, and the user's bucket must fall inside the rollout. Any gate can veto.
- **Q: Why a separate `FlagRecord` instead of adding fields to `FeatureFlag`?**
  Rollout %/targeting are evaluation inputs, not part of a resolved flag's public identity.
  Keeping them internal preserves a minimal public API and a clean layered-model boundary.
- **Q: What happens for a partial rollout with no userId?**
  There's no stable identifier to bucket, so it resolves to the base value rather than guessing;
  partial rollouts are meaningful only with a userId (the `isEnabled(_:userId:)` overload).
- **Q: Why rename the app target to `SampleApp`?**
  An app target and a package target both named `FlagKit` collide on `FlagKit.build` artifacts
  (surfaced by the AppIntents metadata step). Distinct names remove the ambiguity for good.

## Learning Checklist

- ✅ Implement deterministic percentage rollouts with a stable hash
- ✅ Verify rollout distribution and determinism with tests
- ✅ Model and evaluate targeting rules (incl. version comparison)
- ✅ Compose base/targeting/rollout into one engine
- ✅ Thread a rich internal model through the pipeline while keeping a minimal public API
- □ Surface rollout/targeting + network toggle in a debug dashboard (Phase 5)

## Future Improvements

- Phase 5 surfaces rollout info and a userId control in the debug dashboard so bucketing is
  visible interactively, plus a network online/offline toggle.
- Targeting could grow OR-groups and an `in`/`notIn` set operator; the `attributes` map already
  reserves room for custom attributes.
