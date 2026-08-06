# Screenshots

Real captures of the **SampleApp** debug dashboard running on an iPhone 17 simulator (iOS 26
runtime, app deployment target iOS 17). The dashboard is a live view over the SDK.

## Dashboard — online

![FlagKit debug dashboard, online](screenshots/01-dashboard.png)

SDK stats (initialized, **8** flags, cache **Fresh**, last refresh timestamp, `remote: 8`), the
demo **network toggle** (online), and the **rollout tester** — `new_checkout` (50%) resolves to
`Yes` for `user_123`.

## Flags — values, source, rollout & targeting

![Flags list with rollout and targeting metadata](screenshots/02-flags.png)

Every flag with its value, type and `FlagSource`, plus per-flag metadata:

- `beta_banner` → targeting rule `country equals "PK"`
- `min_version_feature` → targeting rule `appVersion greaterThanOrEqual "2.0"`
- `new_checkout` → `rollout 50%`
- `home_config` → a JSON payload

## Offline — cache is still served

![Dashboard offline, still serving cached flags](screenshots/03-offline.png)

With the network toggled **offline**, `refresh()` is skipped, yet the SDK keeps serving flags:
cache status remains **Fresh**, sources still `remote: 8`, and all 8 flags stay available. This is
the offline-first contract in action — reads never fail just because the network is down.

---

*To regenerate:* run the **SampleApp** scheme on a simulator, then
`xcrun simctl io booted screenshot docs/screenshots/<name>.png`.
