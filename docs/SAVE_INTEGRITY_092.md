# Save Integrity 0.9.2

Correction of the findings in the independent review of PR #31 (decision: no go).
How saving works in general is described in `persistence/README.md`.

## Scope

The save store, the save service, the restore paths of progression and relics,
and how the release router reports storage problems. No gameplay balance, world
generator, version number, CI workflow, price or existing fixture was changed.
The save format is still 3.

## Git base

| | |
|---|---|
| Reviewed feature head | `588b153` |
| Main (0.9.1) | `9bd8e7c` |
| Merge base | `f5e53af` |
| Integration | ordinary merge `bef4916`, tree `3c0266b983951e1fa87a13346a668802b8a5501a` |

The tree equals the one reproduced by the review. `persistence/test_save.gd` was
the only conflict. The version from main was kept in full.

## Formats and compatibility

| Format | Written by | Migration |
|---|---|---|
| 1 | Development builds before 0.7.0 | `shards` → `ash_shards`. If both exist, the higher one. |
| 2 | 0.7.0 through 0.9.1 | The ledger records the price paid per upgrade and an `adjustment`. |
| 3 | 0.9.2 | – |

Format 2 is also what the reviewed 0.9.1 writes. `0.9.1-profile.save` and
`0.9.1-run.save` are new fixtures, written by the code on main (`9bd8e7c`) with the
existing `make_fixture.gd`. The older four are byte for byte unchanged, and
`test_recovery.gd` compares all six with their SHA-256.

| Original file, loaded with its own checksum | Balance | 20 load and save cycles |
|---|---|---|
| `0.8.0-profile.save` | 166 | stable |
| `0.8.0-run.save` | 189 | stable, run continues |
| `0.9.0-profile.save` | 166 | stable |
| `0.9.0-run.save` | 193 | stable, run continues |
| `0.9.1-profile.save` | 166 | stable |
| `0.9.1-run.save` | 193 | stable, run continues |

Each cycle uses new service instances and compares the balance in memory and on
disk, prices, claims, settled runs, relics, characters and the whole checkpoint.
Afterwards the directory holds `save`, `save.bak` and one `save.v2.*` that equals
the original file byte for byte. No quarantine file is created.

0.9.1 and older refuse a format 3 save and leave it alone.

## Loading and recovery

1. `Store.find_best` reads `save`, `save.pending` and `save.bak`. It writes nothing.
   One copy in an unknown newer format stops the load.
2. A copy counts only if it can be migrated, has a valid profile, and
   `can_restore_profile` of both services accepts it. The services answer with the
   parser that `restore_profile` uses, so the rules cannot drift apart.
3. The highest accepted generation wins. The services restore it. Still no file
   has changed, so a refusal at this point is harmless too.
4. `Store.recover` first stores every intact refused copy that is at least as new
   (`save.refused.*`), then promotes a winning journal, then repairs `save.bak`.
   If a step fails, saving stays disabled.
5. The run is judged separately. An unusable run is quarantined and never costs
   the profile.
6. If a newer refused copy shows that the run has ended, the run is not revived.
7. New commits are numbered past every intact copy.
8. A commit is refused if the services would not accept it at the next start.

## Findings

### C1 – backup overwritten before the profile was accepted

- **Cause:** the store repaired `save.bak` from a copy that only had passed the
  envelope check. The services refused it afterwards.
- **Correction:** the algorithm above. `persistence/store.gd` (`find_best`,
  `recover`, `commit`), `persistence/save_service.gd` (`_services_accept`,
  `load_profile`, `_ended_later`), `can_restore_profile` in both services.
- **Tests:** `_refused_profiles` (7 kinds of damage × run intact or broken × `save` or
  `save.pending`), `_pending`, `_nothing_usable`, `_refused_storage`,
  `_finished_runs`, `_other_service`.

### H1 – shards without a ledger were lost

- **Cause:** only `{"unlocks": []}` got an opening entry, but `{}` was accepted too.
- **Correction:** `progression/service.gd` has one definition, `_no_ledger`, used for
  accepting and for `with_saved_balance`. Other payloads without a version are
  refused before any write. Providers without that method keep their own payload.
- **Tests:** `_ledgers` (formats 1, 2 and 3 × missing, `{}` and `{"unlocks": []}`, with a
  reward, a purchase, a broken run and blocked quarantine), `_ambiguous_ledgers`.

### H2 – a checkpoint was offered that Continue always refused

- **Cause:** loading never looked at the number of relics.
- **Correction:** more than `MAX_SLOTS` relics is unusable run data. `run_fits` compares
  the run with the slots that were ever bought. A saved run keeps slots whose upgrade
  has retired, through `retired` in the refuge flags. A retired prerequisite no
  longer disables the second slot.
- **Tests:** `_loadouts`, `_slots`, `_routers`.

### M1 – retired relics kept their effects

- **Cause:** the loadout held every saved ID, and effects only ask the loadout.
- **Correction:** `_loadout` holds active relics, `_equipped` the names to save. Pending
  poison waits while Venom Fang is retired. Spent charges are kept.
- **Tests:** `_retired_relics` sends every hook to each of the 15 relics and compares
  the results with an empty loadout.

### M2 – quarantine was reported before it had happened

- **Cause:** the notice was sent before the save, whose result was ignored.
- **Correction:** `quarantine_pending`, `finish_quarantine`, separate texts. The refuge and
  the router retry before they spend shards or start a run.
- **Tests:** `_quarantine_storage`, `_routers`.

### M3 – balances and the ledger

- **Reproduced:** 200 shards in the profile and 193 in the ledger became 193.
- **Correction:** the higher balance is kept once, as an adjustment. A format 3 original
  goes to `save.balance.*`. A value above the account limit is ignored in favour of
  the ledger. Adjustments must be whole and within ±2^53.
- **Not reproduced:** overflow, duplicate purchases, repeated migration credit and new
  charges after a price change were already refused or stable. `_prices` covers them.
- The six historical prices are the only ones ever committed to
  `progression/catalog.gd`.

### M4 – a failed Continue

- **Refusals before the restore:** deep snapshots of the world, gear, economy, random
  streams, relics, profile and ledger showed no change. Not a problem before either.
- **Reproduced:** when the host did not mount the world, Continue still returned true
  and the relics stayed replaced.
- **Correction:** `Checkpoint.apply` mounts the world before it touches anything else and
  reports the result. The relics are rolled back.
- **Tests:** `_atomic`, `_routers`.

## Test results

Godot 4.5.1.stable.official.f62fdbde1, headless, a new `XDG_DATA_HOME` per script.
44 of 44 scripts pass, without script or parse errors.

- `test_integrity.gd`: 800 checks, 0 failures (549 before; the same cases now also
  run on 0.9.1).
- `test_recovery.gd`: 1082 checks, 0 failures. On the merge `bef4916`, before the
  correction, 423 of 1078 checks failed.
- Both were run twice on empty user data.

| Script | Before | After | Leaked resources, before → after |
|---|---|---|---|
| `abilities/smoke.gd` | pass | pass | 0 → 0 |
| `abilities/test_abilities.gd` | pass | pass | 0 → 0 |
| `arsenal/test_arsenal.gd` | pass | pass | 0 → 0 |
| `bosses/expansion_090/test_encounters.gd` | pass | pass | 0 → 0 |
| `builds/test_builds.gd` | pass | pass | 0 → 0 |
| `builds/test_interactions.gd` | pass | pass | 0 → 0 |
| `characters/test_characters.gd` | pass | pass | 0 → 0 |
| `controls/test_mobile.gd` | pass | pass | 0 → 0 |
| `economy/test_run.gd` | pass | pass | 4 → 4 |
| `enemies/expansion/test_expansion.gd` | pass | pass | 4 → 4 |
| `enemies/expansion_090/test_integration.gd` | pass | pass | 0 → 0 |
| `enemies/expansion_090/test_roster.gd` | pass | pass | 0 → 0 |
| `environment/check.gd` | pass | pass | 0 → 0 |
| `exploration/test_exploration.gd` | pass | pass | 0 → 0 |
| `exploration/test_sanctuary.gd` | pass | pass | 0 → 0 |
| `hub/test_refuge.gd` | pass | pass | 0 → 0 |
| `inventory/test_inventory.gd` | pass | pass | 0 → 0 |
| `inventory/test_run.gd` | pass | pass | 4 → 4 |
| `items/test_affixes.gd` | pass | pass | 4 → 4 |
| `items/test_loot.gd` | pass | pass | 0 → 0 |
| `persistence/test_campaign.gd` | pass | pass | 0 → 0 |
| `persistence/test_integrity.gd` | pass | pass | 42 → 0 |
| `persistence/test_recovery.gd` | new | pass | – → 0 |
| `persistence/test_save.gd` | pass | pass | 0 → 0 |
| `progression/test_progression.gd` | pass | pass | 0 → 0 |
| `release/test_departure.gd` | pass | pass | 0 → 0 |
| `relics/test_relics.gd` | pass | pass | 0 → 0 |
| `tests/camera/test_camera.gd` | pass | pass | 0 → 0 |
| `tests/camera/test_hazards.gd` | pass | pass | 0 → 0 |
| `tests/combat.gd` | pass | pass | 0 → 0 |
| `tests/enemy_combat.gd` | pass | pass | 0 → 0 |
| `tests/enemy_visuals.gd` | pass | pass | 0 → 0 |
| `tests/hud_smoke.gd` | pass | pass | 0 → 0 |
| `tests/player_visual.gd` | pass | pass | 0 → 0 |
| `tests/readability.gd` | pass | pass | 0 → 0 |
| `training/test_chamber.gd` | pass | pass | 0 → 0 |
| `traversal/test_traversal.gd` | pass | pass | 0 → 0 |
| `visuals/biomes/test.gd` | pass | pass | 0 → 0 |
| `visuals/characters/test_characters.gd` | pass | pass | 0 → 0 |
| `visuals/test_combat.gd` | pass | pass | 0 → 0 |
| `world/test_checkpoint_090.gd` | pass | pass | 0 → 0 |
| `world/test_expansion.gd` | pass | pass | 0 → 0 |
| `world/test_map.gd` | pass | pass | 0 → 0 |
| `world/test_run.gd` | pass | pass | 0 → 0 |

`test_recovery.gd` prints one expected warning, "Could not restore checkpoint. Save
retained.", from the case where Continue has to fail.

## Leaked resources

`test_integrity.gd` reported 42 resources at exit. The cause is load order, not
objects: loading `persistence/checkpoint.gd` before `main.tscn` is enough, without
running anything. The count does not grow with use. Main does the same (38). The release
scene loads them in the other order and leaks nothing. The test now preloads
`main.tscn` first.

Four suites leak 4 resources each on main, on the merge and now:
`economy/test_run.gd`, `enemies/expansion/test_expansion.gd`, `inventory/test_run.gd`
and `items/test_affixes.gd`. They are unrelated and were left alone.

## Android

Simulated on Linux, headless:

- Stops at 17 points of a commit, twice each: truncated and complete journal, before and
  after the backup, before and after rename. The balance is paid exactly once.
- `save.pending`, `save.bak`, quarantine and refused paths that cannot be written.
- A full disk (256 KiB tmpfs, run by hand, not in the suite) during quarantine,
  recovery and an ordinary commit. The existing files stayed identical.
- Application pause (`test_save.gd`, `test_campaign.gd`).

**No Android device or emulator was used.** Still to be done by hand on a device:

1. Update from an installed 0.9.1 with a saved run. Check balance and Continue.
2. Force-stop during combat, right after a purchase and at a route fork.
3. Send the app to the background in the same places.
4. Fill the storage, start with an unusable run, read the notice, free space, retry.
5. Restart the device shortly after a save.

## Known limits

- `flush` hands data to the system. A power failure before the system writes it
  cannot be excluded.
- If the newest copy is unusable, its progress is not merged into the older one. It is
  kept in `save.refused.*`. That includes the payout of a run that ended there.
- The player is not told when an older copy has taken over. It is only a warning
  signal.
- A file with a damaged checksum is not kept when an older copy takes over.
- A script error inside a callback of the host during Continue is not detected.
- Kept originals are never deleted.

## Commands

```sh
godot --version
godot --headless --import
for script in $(git ls-files '*.gd' |
    grep -E '(^tests/|/test[^/]*\.gd$|abilities/smoke|environment/check)' |
    grep -Ev 'legacy_fixture|camera/(capture|alignment)'); do
  XDG_DATA_HOME=$(mktemp -d) timeout 180 godot --headless -s "$script" ||
    echo "FAILED $script"
done
```

Also search the output for `SCRIPT ERROR` and `Parse Error`. To see the findings in the
old code, copy `persistence/test_recovery.gd`, `persistence/test_integrity.gd` and the
fixtures into a worktree of `bef4916`, import, and run `test_recovery.gd`.
