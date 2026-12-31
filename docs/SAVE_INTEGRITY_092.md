# Save Integrity 0.9.2

Correction of the findings in two independent reviews of PR #31 (both: no go). The
first covered `588b153`, the second `1505694`.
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
2. A copy counts only if it can be migrated, has a valid profile, is accepted by
   `can_restore_profile` of both services, and owns every relic it has paid for. The
   answer depends on the copy alone, never on the account in memory.
3. A copy that lacks a purchase or receipt that an accepted earlier copy has is refused.
4. The highest remaining generation wins. Only if there is none, a second pass accepts
   a copy whose lost relics are proven by its own ledger, and puts them back.
5. Files older than what this session has already saved are refused.
6. `save.refused.*` files that are at least as new as the winner are read again. They
   take part in steps 8 and 9 as if they were still in their old place.
7. `Store.recover` stores every refused copy that is at least as new, then promotes a
   winning journal, then repairs `save.bak`. Only then are the services restored. If a
   step fails, saving stays disabled and the services are as before.
8. The run is judged separately. An unusable run, or one that has ended, is
   quarantined and never costs the profile.
9. New commits are numbered past every known copy.
10. A commit is refused if the services would not accept it at the next start.

A provider without `can_restore_profile` can only be asked by restoring it. It is
restored before step 7 and put back if that step fails.

### Stops during recovery

The refused copy is on disk before its path is reused, and there is no separate
recovery file that could be damaged or forgotten:

| What must survive | Where it is |
|---|---|
| The highest generation | Name of `save.refused.g<N>.*`, valid even if the content is damaged |
| That the run has ended | Content of that file, and `reason` in `run-quarantine.*` |
| When this is over | The first save with a higher number makes the refused copy history |

A truncated `save.refused.*` is written again as long as the original is in place. It
is in place until the kept copy has been read back.

## Rules for shards and ownership

- `claims - prices - relic_spending + adjustment = balance`, always.
- The ledger is the only owner of the balance. `ash_shards` is a copy of it. It counts
  only when there is no ledger at all.
- Every ID in `relic_spending` is owned. The reverse is allowed: relics may be owned
  without a receipt.
- Purchases, receipts and ownership are only ever added.
- A receipt and its payment are in the same commit, or neither is.

## Findings of the first review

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
- **Correction:** first the higher balance, since the second review the ledger, see M6.
  A format 3 original goes to `save.balance.*`. Adjustments must be whole and within
  ±2^53.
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
  reports the result. The relics are rolled back. See 8C for a half mounted world.
- **Tests:** `_atomic`, `_routers`.

## Findings of the second review

The tests are in `persistence/test_permanence.gd`. The case name is in brackets.

### B1 – paid relics lost for good

- **Cause:** each service judged its own part. A missing `owned` was an empty list, and
  the receipts for the same relics were accepted next to it.
- **Correction:** steps 2 to 4 above: `_paid_not_owned`, `_keeps` and `_repairable` in
  `persistence/save_service.gd`. A receipt gives a relic back only if the ledger adds
  up with it. If it only adds up because the migration adjusted it, the save is
  refused and left alone. The original of a repaired save is kept as `save.account.*`.
- **Why an older copy goes first:** it is complete without any reconstruction. The price
  is the progress of the newer copy, which is kept in `save.refused.*`.
- **Tests:** [ownership] 5 kinds of damage × 3 kinds of run × formats 2 and 3 × 3 places ×
  with and without fallback, three starts each. [lost_ledger], [release].

### B2 – an ended run came back after a stop

- **Cause:** the highest generation and the refused copies were only known in memory.
- **Correction:** `Store._read_kept`, `Store.kept`, `_ended_later`. See "Stops during
  recovery". No new file or format.
- **Tests:** [stops] every write and rename of a recovery, stopped before it, after 0, 1,
  8, 31, 32, 33, half, all but one and all bytes, for all six placements, three starts
  each. Also with the kept copy damaged or removed afterwards. [stops_other] does the
  same for the B1 repair and for a settlement with a payout.

### H3 – a failed load changed the live account

- **Cause:** the services were restored before `recover`, and restoring an empty account
  kept the old one.
- **Correction:** recovery comes first. `restore_profile` replaces the whole account, also
  with an empty one. `import_state` still refuses to drop live receipts. The protection
  against rolled back files now compares with what this session has committed.
- **Tests:** [reloads]

### M5 – a receipt without its payment

- **Cause:** `claim_reward` and `settle` raised `ash_shards`, and the commit replaced it
  with the balance of the ledger.
- **Correction:** `_pay`. With a ledger the reward goes through `grant_reward`, under the
  run ID and the event ID. If the commit fails, the credit is taken back before anyone
  hears of it. A provider with a balance but without `grant_reward` is refused.
- **Tests:** [rewards], [release]

### M6 – the higher of two balances won

- **What history allows:** every release since 0.7.0 writes `ash_shards` from the ledger
  in the same commit, and changing character copies both. No release has written a save
  where a ledger and `ash_shards` differ. Without a ledger, `ash_shards` was the only
  balance.
- **Correction:** the ledger wins in both directions. The original is kept. A missing
  ledger still adopts `ash_shards`, so 47 stays 47.
- **Changed contract:** `test_recovery.gd`, `_two_balances`. 200 outside a ledger of 193
  gave 200. It now gives 193. No other existing expectation was changed.
- **Tests:** [balances]

### L1 – generation overflow

- **Correction:** 2^53 and above is not a number the game could have reached. Such a copy
  loads, but the next save counts on from the highest sane number. Until the rename the
  old save wins, so a stop leaves the state before the commit. A failed rename is
  therefore reported as a failed save in this case.
- **Tests:** [generations], [stops_other]

### 8A – what proves that a run has ended

Proof: a receipt for that run ID, a paid victory in the ledger, or a quarantine file that
says so. Also a newer copy that holds another run, or that has no run and unreadable
receipts. A newer copy with no run and readable receipts that do not mention it proves
nothing: the run is kept. [proofs]

### 8B – slots without a purchase history

If the ledger is missing, the saved run itself shows that its slots were bought. The run
may finish with them. `profile.unproven_slots` holds its ID until it ends. It gives no
slots to a new run. Older builds ignore the field. [lost_ledger]

### 8C – a half mounted world

`Checkpoint.apply` now also requires the last step of `start_world` and of `load_room`.
**This is not a rollback of the host.** A host that returns false may be half changed and
has to be discarded, which the router does. What holds is that the relics, the
statistics, the checkpoint and the files are unchanged. An error in a later callback is
still not detected. [mounts]

### 8D – application pause

During recovery, with a waiting quarantine, after a purchase and after a settlement that
could not be saved. No fault was found, before or after the correction. [pauses],
[release]

## Test results

Godot 4.5.1.stable.official.f62fdbde1, headless, a new `XDG_DATA_HOME` per script.
45 of 45 scripts pass, without script or parse errors.

- `test_permanence.gd`: 29763 checks, 0 failures. On `1505694`: 31613 checks, 5545
  failures (the number differs because the old code makes other writes to stop at).
- `test_integrity.gd`: 800 checks, 0 failures.
- `test_recovery.gd`: 1082 checks, 0 failures. On `bef4916` 423 of 1078 failed.

| Case in `test_permanence.gd` | Checks | Failures now | Failures on `1505694` |
|---|---|---|---|
| ownership (B1) | 6717 | 0 | 1796 |
| lost_ledger (B1, 8B) | 415 | 0 | 291 |
| proofs (8A) | 721 | 0 | 10 |
| stops (B2) | 15140 | 0 | 742 |
| stops_other (B1, L1) | 5224 | 0 | 2500 of 7084 |
| reloads (H3) | 185 | 0 | 93 |
| rewards (M5) | 48 | 0 | 23 |
| balances (M6) | 316 | 0 | 27 |
| generations (L1) | 921 | 0 | 57 |
| mounts (8C) | 8 | 0 | 4 |
| pauses (8D) | 44 | 0 | 0 |
| release | 24 | 0 | 2 of 14 |

Twelve safeguards were removed one at a time, by hand. Each time the case for it failed.

A save written by the 0.9.1 code (`9bd8e7c`) in its own user directory was opened there by
this version through the release router: Continue worked in three starts, with the same
history, health, gold, relics and 193 shards.

"Before" and "After" in the table are the first correction.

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
| `persistence/test_permanence.gd` | – | new, pass | – → 0 |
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
retained.", from the case where Continue has to fail. `test_permanence.gd` prints "Write
failed. Reload before retrying." for the settlements it blocks.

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

- Stops at every write of a recovery and of a settlement, see B2.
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
- A script error in a callback of the host after the world is mounted is not detected
  during Continue. A host that failed may be half changed and must be discarded.
- If the purchase history is lost and no other copy has it, the shards and relics stay
  but the upgrades cannot be proven and are gone. The original is in `save.account.*`.
- If the relics list is lost in the only copy, relics that never had a receipt cannot be
  known. No release has created such relics.
- If the only copy lacks paid relics and its ledger did not add up before the migration,
  it is refused. The player then cannot play until the file is repaired by hand.
- A format 2 ledger whose own balance does not fit its history keeps that balance, as an
  adjustment. Two existing tests require this. No release could load such a save.
- Files that were rolled back while the game runs are refused until the next start. Then
  they are accepted: nothing outside the directory remembers what was there before.
- If the refused copy is destroyed after its path was reused, but before the quarantine
  file is written, nothing is left to tell that the run had ended.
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
old code, copy `persistence/test_permanence.gd` into a worktree of `1505694`, import and run
it. One case can be run alone: `-s persistence/test_permanence.gd -- stops`. For the
first review, copy `persistence/test_recovery.gd`, `persistence/test_integrity.gd` and the
fixtures into a worktree of `bef4916`, import, and run `test_recovery.gd`.
