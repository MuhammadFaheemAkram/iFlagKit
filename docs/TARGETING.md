# Targeting

**Targeting** enables a flag only for contexts that match a set of rules — e.g. a specific
country, a minimum app version, or a userId pattern.

## The rule model

```swift
public struct TargetingRule: Sendable, Codable, Equatable {
    public enum Attribute: String { case country, appVersion, userId }
    public enum Operator: String {
        case equals, notEquals
        case greaterThanOrEqual, lessThanOrEqual   // dotted-version comparison
        case hasPrefix, hasSuffix, contains
    }
    public let attribute: Attribute
    public let `operator`: Operator
    public let value: String
}
```

Rules are `Codable`, so the backend payload carries them directly:

```json
{
  "key": "beta_banner",
  "value": "true",
  "type": "boolean",
  "targetingRules": [
    { "attribute": "country",    "operator": "equals",             "value": "PK"  },
    { "attribute": "appVersion", "operator": "greaterThanOrEqual",  "value": "2.0" }
  ]
}
```

## The evaluation context

Rules are evaluated against an `EvaluationContext`:

```swift
public struct EvaluationContext: Sendable, Equatable {
    public var userId: String?
    public var country: String?
    public var appVersion: String?
    public var attributes: [String: String]   // reserved for future rule kinds
}
```

At `initialize` the SDK derives a default context from the device locale
(`Locale.current.region`) and host app version (`CFBundleShortVersionString`). Override anytime:

```swift
FlagKit.setContext(EvaluationContext(country: "PK", appVersion: "2.1"))
// or just the userId (also used for rollout):
FlagKit.setUserId("user_25")
```

The `isEnabled(_:userId:)` overload injects that call's `userId` into the context for evaluation.

## Matching rules

`TargetingEvaluator`:

- **AND semantics** — a flag matches only if **every** rule matches. No rules ⇒ matches
  unconditionally.
- **Missing attribute ⇒ no match** — a context can't satisfy a condition it has no value for.
- **Operators:**
  - `equals` / `notEquals` — string equality.
  - `hasPrefix` / `hasSuffix` / `contains` — substring checks (e.g. `userId hasSuffix "5"`).
  - `greaterThanOrEqual` / `lessThanOrEqual` — **dotted-version** comparison: `"2.1.3" ≥ "2.0"`,
    with missing components treated as `0` (`"2.0" == "2.0.0"`).

```swift
// Version comparison used by >= and <=
TargetingEvaluator.compareVersions("2.1.3", "2.0")   // 1  (a > b)
TargetingEvaluator.compareVersions("2.0",   "2.0.0") // 0  (equal)
TargetingEvaluator.compareVersions("1.9",   "2.0")   // -1 (a < b)
```

## How targeting combines with the rest

`isEnabled` gates in order:

```
base value truthy?  →  targeting matches context?  →  rollout bucket < percentage?
```

Targeting can veto a flag that is otherwise `true` and fully rolled out. Value getters
(`getString`/`getInt`/`getDouble`) are **not** gated — only on/off decisions.

## Extending

The `attributes` map is a deliberate escape hatch for custom attributes; adding an `in`/`notIn`
set operator or OR-groups would be a natural next step (see [ROADMAP.md](ROADMAP.md)).
