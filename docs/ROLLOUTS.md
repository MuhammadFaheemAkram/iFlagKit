# Rollouts

A **percentage rollout** enables a feature for a stable fraction of users — 10%, then 25%, then
50%, then everyone — so you can release gradually and watch metrics before going wide.

## Determinism is the whole point

The same user must get the same answer every time: across launches, across devices, and as you
raise the percentage. That rules out Swift's `Hasher` (randomly seeded per process). FlagKit uses
**FNV-1a**, a tiny, well-distributed, fully deterministic hash:

```swift
enum Hashing {
    static func fnv1a(_ s: String) -> UInt64 { /* offset basis, XOR byte, × prime */ }
    static func bucket(key: String, userId: String) -> Int {
        Int(fnv1a("\(key):\(userId)") % 100)   // 0...99
    }
}
```

Hashing `key + userId` (not just `userId`) means a user's bucket is **independent per flag** — a
user unlucky on one rollout isn't systematically excluded from all of them.

## Inclusion rule

```swift
struct RolloutEvaluator {
    func isIncluded(key: String, userId: String, percentage: Int) -> Bool {
        if percentage >= 100 { return true }
        if percentage <= 0   { return false }
        return bucket(key: key, userId: userId) < percentage   // strict "<"
    }
}
```

Using **`bucket < percentage`** makes rollouts **monotonic**: raising the percentage only ever
*adds* users. Someone included at 25% stays included at 50%, 75%, 100% — you never flip an
existing user back out, which would be a jarring regression mid-rollout.

## Using it

```swift
// Explicit per-user (recommended for rollouts):
if FlagKit.isEnabled("new_checkout", userId: "user_123") { … }

// Or set an ambient userId once:
FlagKit.setUserId("user_123")
if FlagKit.isEnabled("new_checkout") { … }

// Debug: see exactly which bucket a user lands in
let bucket = FlagKit.rolloutBucket(key: "new_checkout", userId: "user_123")  // 0...99
```

A flag's rollout percentage comes from the backend payload:

```json
{ "key": "new_checkout", "value": "true", "type": "boolean", "rolloutPercentage": 50 }
```

## How rollout combines with the rest

`isEnabled` applies three gates in order (see [TARGETING.md](TARGETING.md)):

```
base value truthy?  →  targeting matches?  →  rollout bucket < percentage?
```

**No userId + partial rollout:** there's no stable identifier to bucket, so the flag resolves to
its base value rather than guessing. Partial rollouts are only meaningful with a userId.

## Distribution

Over many userIds the included fraction closely matches the percentage. The test suite verifies
this across 10,000 ids at 10/25/50/75% (within ±3 percentage points) plus determinism and
monotonicity — see [TESTING.md](TESTING.md).
