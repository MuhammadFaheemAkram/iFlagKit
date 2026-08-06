# Contributing to FlagKit

Thanks for your interest! FlagKit is a learning-focused, production-inspired feature-flag SDK.
Contributions that improve clarity, correctness, tests, or docs are very welcome.

## Getting started

```bash
git clone <repo>
cd FlagKit
# Run the SDK's tests (no simulator needed):
cd Packages/FlagKit && swift test
# Or open the app:
open FlagKit.xcodeproj   # then run the "SampleApp" scheme on an iOS 17+ simulator
```

Requirements: **Xcode 16+** (developed against Xcode 26), **Swift 6**, **iOS 17+**.

## Project layout

- `Packages/FlagKit/` — the SDK (a local Swift Package). Public API in `Sources/FlagKit/Public`,
  implementation in `Sources/FlagKit/Internal`.
- `SampleApp/` — the SwiftUI demo/debug dashboard (target & scheme: **SampleApp**).
- `docs/` — design and learning docs.

## Guidelines

- **Keep the public API minimal.** New capability should be `internal` unless a host app genuinely
  needs it. Prefer extending `FlagDetails`/`FlagKitStats` over widening `FeatureFlag`.
- **Swift 6, strict concurrency.** Shared mutable state must be actor-isolated or lock-guarded.
- **Reads never throw and never block on the network.** Preserve the offline-first contract.
- **Tests first-class.** Add Swift Testing (`@Test`/`#expect`) coverage for new behavior; keep
  time- and network-dependent logic deterministic (inject `now`, use the fake monitor/service).
- **Match the surrounding style.** Brief comments explain *why*/architecture, not obvious code.
- **File headers**: `// Created by BitFuse on DD/MM/YYYY.`

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `type(scope): message`, e.g.
`feat(targeting): add notIn operator`, `fix(cache): guard empty targeting data`, `docs(readme): …`.

## Pull requests

1. Ensure `swift test` passes and the `SampleApp` scheme builds.
2. Update relevant docs (`docs/*`, README).
3. Fill in the PR template.

By contributing you agree your contributions are licensed under the [MIT License](LICENSE).
