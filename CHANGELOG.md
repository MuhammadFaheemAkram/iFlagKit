# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project follows a phased
development plan (see [docs/ROADMAP.md](docs/ROADMAP.md)).

## [Unreleased]

### Added
- **Phase 6 — Documentation & CI**: full docs set (`SDK_DESIGN`, `FEATURE_FLAGS`, `ROLLOUTS`,
  `TARGETING`, `CACHE_POLICY`, `ARCHITECTURE`, `TESTING`, `LEARNING_NOTES`, `INTERVIEW_NOTES`,
  `ROADMAP`, `SCREENSHOTS`), community health files (LICENSE, CONTRIBUTING, CODE_OF_CONDUCT,
  SECURITY), GitHub issue/PR templates, and a GitHub Actions CI workflow building & testing the
  package and the sample app. Real simulator screenshots added under `docs/screenshots/`.

### Changed
- Lowered the sample app's iOS deployment target from 26.5 to **17.0** for portability and to
  match the SDK.

## [Phase 5] — Dashboard + SDK Features
### Added
- `NetworkMonitor` protocol with real (`NWPathMonitor`) and controllable fake implementations.
- Refresh gating on connectivity + auto-refresh on reconnect.
- `FlagKitStats` (`FlagKit.stats()`), `FlagDetails` (`allDetails()`/`details(for:)`),
  `rolloutBucket(key:userId:)`.
- SwiftUI debug dashboard (stats, network toggle, rollout tester, per-flag rollout/targeting).

## [Phase 4] — Rollouts + Targeting
### Added
- Deterministic percentage rollout via stable FNV-1a hashing (`isEnabled(key:userId:)`).
- `TargetingRule` + `TargetingEvaluator`; combined `FlagEvaluator`.
- `EvaluationContext` + `FlagKit.setContext(_:)` / `setUserId(_:)`.
### Changed
- Renamed the app target to **SampleApp** to avoid a build-artifact collision with the package.

## [Phase 3] — Remote Config Pipeline
### Added
- `RemoteConfigService` + `FakeRemoteConfigService` (bundled JSON, simulated latency, error toggle).
- `refresh()` wired to fetch → cache → publish; offline fallback; typed evaluation + source tracking.

## [Phase 2] — Storage + Cache Layer
### Added
- SwiftData `FlagEntity` + `FlagStore` (`@ModelActor`), `FlagRepository`, `CachePolicy`/`CacheStatus`,
  `UserDefaults` last-refresh metadata; snapshot hydration on init (offline-first).

## [Phase 1] — SDK Foundation
### Added
- Local Swift Package + sample app wiring; public API skeleton; `FlagKitConfig`, `FeatureFlag`,
  `FlagType`, `FlagSource`; synchronous snapshot store + coordinating actor.
