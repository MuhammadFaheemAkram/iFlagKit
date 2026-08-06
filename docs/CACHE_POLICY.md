# Cache Policy

FlagKit is **offline-first**: flags are persisted locally so they survive restarts and are served
when the network is unavailable. This doc explains where flags are stored and how freshness is
computed.

## Storage

- **Flags** live in the SDK's **own** SwiftData container, `FlagKitCache.store`, in Application
  Support (`FlagStoreFactory.makeContainer`). A separate schema (`FlagEntity`) means the SDK never
  collides with a host app's SwiftData stack. Tests use an in-memory container.
- **Last-refresh timestamp** is a single scalar kept in `UserDefaults` behind `MetadataStore`
  (a whole entity would be overkill for one date).

Access to SwiftData is serialized through `FlagStore`, a `@ModelActor`; non-`Sendable`
`FlagEntity` instances are mapped to `FlagRecord`/`FeatureFlag` before crossing the actor.

## Write-through caching

`refresh()` persists **before** publishing to the read snapshot:

```
RemoteConfigService.fetchFlags() → [FlagDTO] → [FlagRecord]
   → FlagStore.saveAll(...)  (persist)  + metadata.setLastRefreshDate(now)
   → snapshot.replaceRecords(...)       (serve)
```

So any value the app might act on is already durable — a crash right after a fetch can't lose it.
On the next launch the snapshot is hydrated from this cache before any network activity.

## Freshness: `CacheStatus`

```swift
public enum CacheStatus: String { case fresh, stale, expired, empty }
```

Computed by the pure `CachePolicy` from the cache's **age** relative to the configured
`refreshInterval` and `cacheExpiration`:

```
age = now − lastRefresh

empty    → no flags cached, or no last-refresh timestamp
fresh    → age < refreshInterval
stale    → refreshInterval ≤ age < cacheExpiration      (refresh recommended)
expired  → age ≥ cacheExpiration                        (refresh strongly recommended)
```

Configured via `FlagKitConfig`:

```swift
FlagKitConfig(apiKey: "…",
              refreshInterval: .seconds(3600),     // fresh window
              cacheExpiration: .seconds(86_400))   // usable window
```

### Important: status drives *recommendations*, not availability

Even `stale` and `expired` caches are **still served**. `CacheStatus` only signals whether a
refresh is advisable (and is shown in the debug dashboard). This is the crux of offline-first:
old data beats no data, and the caller can always fall back to its own default.

`CachePolicy.status(flagCount:lastRefresh:now:)` takes `now` as a parameter (no internal clock),
so every fresh/stale/expired boundary is deterministically unit-tested.

## Clearing

```swift
FlagKit.clearCache()   // clears the in-memory snapshot AND the persistent store + last-refresh
```

After clearing, `cacheStatus()` is `.empty` and reads fall back to caller defaults until the next
`refresh()`.

## Inspecting

```swift
let status = await FlagKit.cacheStatus()
let when   = await FlagKit.lastRefreshDate()
let stats  = await FlagKit.stats()   // includes cacheStatus, lastRefresh, sourceCounts
```
