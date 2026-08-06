# Roadmap

FlagKit was built in six strict phases. All are complete.

| Phase | Focus | Commit | Status |
|-------|-------|--------|--------|
| 1 | SDK foundation: package + app wiring, public API skeleton, models | `feat(sdk): setup flagkit foundation` | ✅ |
| 2 | Storage + cache layer (SwiftData, `FlagRepository`, cache policy) | `feat(cache): implement flag storage and cache layer` | ✅ |
| 3 | Remote config pipeline, refresh, offline-first, typed evaluation | `feat(remote): implement remote config pipeline` | ✅ |
| 4 | Rollouts (stable hashing) + targeting engine | `feat(targeting): implement rollouts and targeting engine` | ✅ |
| 5 | Debug dashboard, SDK stats, network monitor | `feat(debug): implement dashboard and sdk management tools` | ✅ |
| 6 | Documentation & CI | `docs(project): finalize flagkit sdk showcase` | ✅ |

Per-phase deep-dives live in `docs/PHASE_1_SUMMARY.md` … `docs/PHASE_6_SUMMARY.md`.

## Possible future work

These are natural extensions, not committed work:

### SDK
- **Auto-refresh on interval** (and optional `BGTaskScheduler` background refresh) built on the
  existing `refresh()` + `refreshInterval`.
- **Real `URLSessionRemoteConfigService`** implementing `RemoteConfigService` (with
  ETag / If-Modified-Since), dropped in where the fake is constructed.
- **Richer targeting** — `in`/`notIn` set membership, OR-groups, and custom attributes via the
  reserved `EvaluationContext.attributes` map.
- **Variant flags** — return different values (not just on/off) per targeting/rollout segment.
- **Schema migration plan** for `FlagEntity` as fields grow.

### Dashboard / tooling
- Per-flag manual override toggles for local testing.
- An evaluation/audit log (which flag resolved to what, and why).
- Distinguish expensive/constrained network paths for data-saver behavior.

### Quality
- Snapshot/UI tests for the dashboard.
- Performance benchmarks for large flag sets.
