# Feature Flags

## What a flag is

A flag is a named, typed, remotely-controllable value. In FlagKit its resolved public form is
`FeatureFlag`:

```swift
public struct FeatureFlag: Sendable, Identifiable, Equatable {
    public var id: String { key }
    public let key: String          // "new_home_screen"
    public let value: String        // raw value, always a String
    public let type: FlagType       // how to interpret `value`
    public let source: FlagSource   // where it resolved from
    public let lastUpdated: Date
}
```

Values are stored as `String` and interpreted per `type` — this keeps one storage/wire shape for
every kind of flag, with typed accessors doing the parsing.

## Flag types

```swift
public enum FlagType: String { case boolean, string, int, double, json }
```

| Type | Example raw value | Read with |
|------|-------------------|-----------|
| boolean | `"true"` | `isEnabled(_:)` |
| string | `"modern"` | `getString(_:default:)` |
| int | `"30"` | `getInt(_:default:)` |
| double | `"15.5"` | `getDouble(_:default:)` |
| json | `"{\"columns\":2}"` | `getValue(_:)` (raw string) |

Boolean parsing accepts `true/false`, `1/0`, `yes/no`, `on/off` (case-insensitive).

## Reading flags

```swift
if FlagKit.isEnabled("new_home_screen") { showNewHome() }
let pageSize = FlagKit.getInt("feed_page_size", default: 20)
let theme    = FlagKit.getString("home_theme", default: "classic")
let discount = FlagKit.getDouble("discount_percentage", default: 0.0)
let raw      = FlagKit.getValue("home_config")   // String? for JSON payloads
```

Every read is **synchronous** and **total**: if the flag is missing, mis-typed, or the SDK is
still starting up, you get the default you passed. Reads never throw and never touch the network.

### Boolean vs value flags

- `isEnabled` runs the full engine: **base value AND targeting AND rollout** (see
  [ROLLOUTS.md](ROLLOUTS.md), [TARGETING.md](TARGETING.md)).
- `getString`/`getInt`/`getDouble`/`getValue` return the configured value directly — they are
  *not* gated by targeting/rollout. (Variant-per-context is out of scope.)

## Evaluation order & source tracking

```
remote (freshly refreshed)  →  cache (persisted)  →  caller's default
```

The resolved `FlagSource` records which of these produced the value:

```swift
public enum FlagSource: String, Hashable { case `default`, cache, remote }
```

- On launch, cached flags hydrate the snapshot as `.cache`.
- After a successful `refresh()`, flags are `.remote`.
- A key with no flag resolves to the caller's default (conceptually `.default`).

`FlagKit.flag(for:)` exposes the resolved record (value, type, source, timestamp), and
`FlagKit.allFlags()` / `FlagKit.allDetails()` power the debug dashboard.

## Example payload

The bundled fake backend (`Sources/FlagKit/Resources/flags.json`):

```json
{
  "flags": [
    { "key": "new_home_screen", "value": "true", "type": "boolean", "rolloutPercentage": 100 },
    { "key": "new_checkout", "value": "true", "type": "boolean", "rolloutPercentage": 50 },
    { "key": "beta_banner", "value": "true", "type": "boolean",
      "targetingRules": [ { "attribute": "country", "operator": "equals", "value": "PK" } ] },
    { "key": "feed_page_size", "value": "30", "type": "int" },
    { "key": "home_theme", "value": "modern", "type": "string" },
    { "key": "discount_percentage", "value": "15.5", "type": "double" }
  ]
}
```

`rolloutPercentage` and `targetingRules` are optional; absent means 100% / no restriction.
