# Save Integrity 0.9.2

Correction of the findings in five independent reviews of PR #31 (all: no go). The
first covered `588b153`, the second `1505694`, the third `120127b`, the fourth `345d55a`,
the fifth `8129a16`.
How saving works in general is described in `persistence/README.md`.

## Scope

The save store, the save service, the restore paths of progression and relics,
how the release router reports storage problems, and when a design bought from the
blacksmith is saved. No gameplay balance, world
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

1. `Store.find_best` reads `save`, `save.pending`, `save.bak` and the list of files, once.
   It writes nothing. Everything below is decided from what it saw then. If any of that
   could not be read the load stops, see "Files that cannot be read". One copy in an
   unknown newer format stops it too.
2. A copy counts only if it can be migrated, has a valid profile, is accepted by
   `can_restore_profile` of both services, and owns every relic it has paid for. The
   answer depends on the copy alone, never on the account in memory.
3. A copy that contradicts the permanent history of an accepted earlier copy is
   refused, see "Permanent history".
4. The highest remaining generation wins. Only if there is none, a second pass accepts
   a copy whose lost relics are proven by its own ledger, and puts them back. The
   ledger must add up without any adjustment.
5. Files that lack permanent history this session has already saved are refused. An
   older checkpoint with the same history is accepted: this guards what the player
   owns, not the generation.
6. `save.refused.*` files that are at least as new as the winner are read again. They
   take part in steps 8 and 9 as if they were still in their old place.
7. `Store.recover` stores every refused copy that is at least as new, then promotes a
   winning journal, then repairs `save.bak`. Only then are the services restored. If a
   step fails, saving stays disabled and the services are as before.
8. The run is judged separately. An unusable run, or one that has ended, is
   quarantined and never costs the profile. A run whose victory is already paid is
   completed: it is settled and counted, without another payment.
9. New commits are numbered past every known copy.
10. A commit is refused if the services would not accept it at the next start.

A provider without `can_restore_profile` can only be asked by restoring it. It is
restored before step 7 and put back if that step fails.

### Files that cannot be read

| What a look at a file shows | How it is known | What follows |
|---|---|---|
| Missing | Opening fails with "file not found", and the folder does not list it. Or a folder has its name | Normal. Without any file this is a new player |
| Damaged | Read from beginning to end, twice, and the digest or the content is wrong both times | Counts as no copy. May be replaced |
| Intact | The digest is right | Judged as above |
| Unreadable | Everything else: access denied, a short read, a read error, a folder that cannot be listed or that does not agree with the files | Nothing is decided and nothing is changed |

`FileAccess.file_exists` is not used for this. In Godot 4.5.1 it says no for a file that is
there when the folder refuses access, and `DirAccess.get_files_at` gives an empty list for
a folder that cannot be listed. The error of the attempt to open tells them apart.

Each file gets three tries. If one of the three copies is still unreadable, `load_profile`
returns false with `can_retry_load()`. Nothing can be saved, bought, started or continued
then, and an application pause writes nothing. The services keep the state they had. The
release says "Save not read" and offers **Try again**. Starting a run tries again as well.
Nothing has to be deleted, and as nothing was written, the newest save wins when it is back.

Kept files matter only if they can tell that the run in the loaded save has ended: those
in `save.refused.*` and `run-quarantine.*` that the save did not come after.

| | Example | With a run in the save | Without |
|---|---|---|---|
| A | It is history: a lower number, or named in `superseded` | Not opened | Not opened |
| B | It has a later proof that the run ended | The run is quarantined | No effect |
| C | It cannot be read yet | The load stops, as above | The game goes on |
| D | It is damaged | Proves nothing, the run goes on | No effect |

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

## What a save call guarantees

These are one commit each. Everything in the row is saved, or nothing is.

| Action | In the same commit |
|---|---|
| Clearing a room | Checkpoint, boss, biome, elite and miniboss rewards, weapon discoveries, designs bought with the ore of the run |
| Ending a run | Rewards of the last room, victory and first victory, receipts, statistics, `settled`, designs bought since the checkpoint, removal of the checkpoint |
| `claim_reward` | Receipt and payment |
| Purchase | Price paid, ownership, balance |

The exception is `boss_reward_for`, a hook that the release does not use. It is a
commit of its own before the ending, and is paid once per room.

**The commit point is a complete `save.pending` that has been read back.** Before it
nothing has happened. After it the next start finds the new save, whatever happens to
`save.bak` and the rename.

| Result | `Store.outcome` | Meaning | Afterwards |
|---|---|---|---|
| true | `SAVED` | The new state is the save, also after a restart | If the rename failed, nothing more is saved until a reload |
| false | `FAILED` | The old state is the save, also after a restart | The caller may retry. After a failed journal it has to reload first |
| false | `UNKNOWN` | The journal could not be verified and not be removed, readable or not | Nothing more is saved. Only a reload can tell. The answer stays `UNKNOWN` until then, also after a pause |

A journal that fails its verification is removed, so `UNKNOWN` needs two errors. It is
never reported as saved. No later operation can build on the guess, because the store
refuses every write until files and memory have been compared by a reload.

### A run that has ended but is not saved

`settle` keeps the result in memory as a pending settlement. The account in play then
shows the rewards. Until they are on disk every other save is refused, and
`save_profile`, an application pause, another `settle` and every choice in the refuge
try the settlement first. The first outcome stands.

- When it succeeds: the run has ended, paid once.
- If the game stops before that: the disk has the run without any of its final
  rewards, and it can be continued and won. Nothing about the pending settlement is
  stored, so there is nothing to clean up. Rewards of earlier rooms stay.
- If the ending is refused before it reaches the disk, the credits are taken back.

A room reward that cannot be saved is taken back too, and the room cannot be left until
its checkpoint is saved. The archivist and the refuge say whether to free storage and
retry, or to restart.

### Listeners

While the ledger is ahead of the disk, its `changed` signal and the `warning` of the save
service wait. They are sent when the transaction is over and the service is up to date,
so a listener may save at once. A refused transaction sends no `changed`.

The same holds for a whole `load_profile`, with `quarantine_finished`. A listener sees the
account as it is after the load, once. A failed load only sends its reason. If a listener
loads again it gets the result of the load it is told about, so a retry has to wait until
the signal is over. A service that calls `save_profile`, `load_profile` or an application
pause from inside a load or a commit is refused.

### Designs and ore

Ore belongs to the run, a design to the player. The blacksmith takes the ore in the run
at once, and both are saved by the next checkpoint or by the ending of the run. In an
unfinished room that is when the room is cleared. If the game is closed before, the
player has the ore again and not the design, like all other spending since the entry.
The blacksmith says so. Nothing is refused and no price has changed.

Other permanent things that a run can give were checked: weapon discoveries, secrets,
trials and their receipts are saved with the checkpoint, statistics and characters with
the ending, rewards as above. Upgrades, relics and the character are bought or chosen in
the refuge, never during a run.

### Permanent history

A newer copy must have everything the newest accepted older copy has. Only what the
older copy has is compared, so a profile from before a field existed is never refused
for lacking it.

| Kind | Fields | Rule |
|---|---|---|
| Permanent, only grows | `characters.unlocked` with retired IDs (a list of texts, as the character service reads it), `achievements`, `weapon_discoveries`, `arsenal_discoveries`, `relics.owned`, ledger `owned` | No ID may disappear |
| Permanent, written once | `settled`, `claims`, ledger `claims`, `prices`, `relic_spending` | Same key, same value |
| Lifetime counters | `statistics`, with `bestiary`, `weapon_usage`, `discovered_items` and the optional secret fields | May not go down or disappear |
| Set by a migration only | Ledger `adjustment` | Same value. If only the older copy, just migrated, has one, a newer copy that adds up without it wins |
| May change | `characters.selected`, `relics.loadout`, new keys | Not compared |
| Derived | `ash_shards`, ledger `balance` | Checked inside each copy |
| Run | `run`, `unproven_slots` | Judged separately |

Values are compared with saved history, never with the catalog of today. Counters are
not merged: a refused copy is kept as a file, and nothing is picked from it. This finds
damage and contradictions. It is no protection against somebody who edits all copies.

### Numbers near the end of the range

The next number is one past the highest known. When that reaches 2^53, the current save is
first written again with an ordinary number, unchanged, to `save.pending`, `save.bak`
and `save`. Only when all three are done may new content use the ordinary numbers. A
stop or error on the way leaves copies with the same content, so it does not matter
which one wins. If it cannot be completed, the commit fails and nothing has changed.
Renumbering happens once, not at every save.

After that, a refused copy or quarantine file may have a higher number than every later
save. So each save names the kept files it came after when their numbers do not show it,
in `superseded`, a list of file names beside `version`. It is part of the same write.
Named files are history: they prove nothing, are not counted, and cannot win later if
another build could read them. Renumbering alone only names what was history before, so
evidence that a run has ended survives a stop there. Ordinary saves have no such
field. The format is still 3, and a save without the field works as before.

A file is only named in `superseded` when its content has been read, whole or damaged, or
when it is a kind that is never evidence. One that could not be read (C, without a run) is
named in `unread` instead. That is safe because a run that starts later cannot have
ended in a file that was there before. When the file can be read again it moves to
`superseded`. Without the name it would come back as "newer", and every new run would
be lost as in R3-B1.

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
  loads, but the next save counts on from the highest sane number. How this is done was
  replaced after the third review, see R2-H1.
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

## Findings of the third review

All were reproduced on `120127b` with the scripts of the review. The tests are in
`persistence/test_transactions.gd`, the case name is in brackets. They start from
`fixtures/0.9.1-last-boss.save`, a run in front of the last boss (biome 8, generation 69,
261 shards). It was written by the 0.9.1 code (`9bd8e7c`) for the review and is its
`last-run.save`, SHA-256
`a19d6ec1918daf4c66b3f494682ce9ca7202f99bcb4765b02ae66591f260097c`.

### R2-B1 – a victory was paid while the run went on

- **Cause:** the campaign credited the ledger before `settle`. When that failed, the
  credit stayed in memory and the next pause saved it together with the old checkpoint.
  Rooms had the same gap before their checkpoint.
- **Correction:** `settle` and `capture_checkpoint` take the reward as a callable and run
  it inside their commit. The pending settlement above.
- **Saves already damaged this way:** they are completed when they are loaded.
- **Tests:** [last_boss] [last_retries] [last_faults] [last_stops] [endings] [rooms]

### R2-B2 – characters and statistics could disappear

- **Cause:** `_keeps` did not look at them.
- **Correction:** "Permanent history". Without a better copy the save still loads, and the
  original is kept as `save.account.*`.
- **Tests:** [history] 20 kinds of loss × 3 places × 3 starts, and each one alone.

### R2-B3 – contradicting amounts replaced a good backup

- **Cause:** `_keeps` compared the keys of receipts, not their values.
- **Correction:** amounts, prices, relic payments and adjustments are compared. A relic is
  never repaired from a ledger with an adjustment. A single old copy still keeps its
  balance, as two older tests require.
- **Tests:** [money]

### R2-H1 – wrong answers after an extreme generation

- **Cause:** the new save had a lower number than the copy it had to beat.
- **Correction:** "Numbers near the end of the range".
- **Tests:** [extremes] 7 numbers × 3 places × 3 calls × 6 errors, [extreme_stops]

### R2-M1 – a refused reward could be on disk

- **Correction:** `Store.outcome`, removal of an unverified journal.
- **Tests:** [unconfirmed]

### Smaller findings

- **A, session guard:** intended, see step 5. A test holds it.
- **B, `unproven_slots`:** a ledger with purchases overrules it. It ends with the run,
  however the run ends. [slots]
- **C, old evidence:** a quarantine file from before the loaded save no longer blocks its
  run. Evidence from the same save or later does. [evidence]
- **D, event IDs:** `claim_reward` refuses `victory`, `death` and `abandon`. [evidence]
- **E, standalone campaign:** a failed Continue builds a whole new world behind the menu.
  The router discards the scene, as before. [notices]
- **F, notice:** the router tells the player when an older copy took over, and that recent
  progress may be missing. It then promises nothing about permanent progress. [notices]

## Findings of the fourth review

All seven were reproduced on `345d55a` with the scripts of the review, with the same
output. The tests are in `persistence/test_continuity.gd`.

### R3-B1 – confirmed new runs disappeared after renumbering

- **Cause:** the order of a save and a refused copy was read from their numbers alone. A
  copy with 2^53-1 stayed newer than everything saved later with ordinary numbers, and
  its other run ID "proved" that each new run had ended. 2^53-2 had the same fault.
- **Correction:** `superseded`, above.
- **Tests:** [new_runs] 9 numbers × 3 places × 2 kinds of refusal × 3 runs in a row, each
  started, saved twice and ended with restarts between. [new_run_stops],
  [new_run_faults] pairs of errors, [ended_runs] the opposite direction, [later_builds]

### R3-B2 – designs without paying

- **Cause:** the router saved the design at once, together with the checkpoint from the
  entry of the room, which still had the ore. Also in 0.9.1.
- **Correction:** "Designs and ore". A design already saved by an older build is kept.
- **Tests:** [smith], [smith_faults], through the real buttons and the release router

### Smaller findings

- **R3-M1, `UNKNOWN` became `FAILED`:** it now stays. A journal that exists but cannot be
  read is unknown too. [unknown]
- **R3-M2, a listener counted a victory twice:** see "Listeners". [listeners]
- **R3-M3, a generic `victory` reward ended a run:** `claim_reward` leaves a receipt in the
  profile too, the campaign does not. With such a receipt the run goes on, and can
  still be ended. The event is not paid again. [victory_receipts]
- **R3-M4, `characters.unlocked` as a dictionary:** it is not what the character service
  reads, so the older copy wins. Alone, the save loads and the original is kept. [rosters]
- **Signals at a refused checkpoint:** the code was right, the test was missing. [signals]

## Findings of the fifth review

All were reproduced on `8129a16` with the 26 scripts of the review, with the same output.
The tests are in `persistence/test_unreadable.gd`.

### R4-B1 – a confirmed victory was overwritten

- **Cause:** a file that could not be opened counted as no copy. The older save was
  loaded, and the next pause wrote over the journal that had the victory. Also on main.
- **Correction:** "Files that cannot be read".
- **Tests:** [copies] newest copy × hidden copy × state of the others × five ways to fail ×
  three times to come back × four numbers, each with every action of a player and three
  restarts. [states], [answers]. With real permissions: [permissions], and [game], which
  beats the last boss through the release router

### R4-B2 – `superseded` hid the proof that a run had ended

- **Cause:** a kept file that could not be read was skipped in silence. With an ordinary
  number the next save passed it, with an extreme one its name went into `superseded`.
- **Correction:** the four kinds A–D, and `unread`.
- **Tests:** [evidence_files], [evidence_stops] stopped at each write on the way from the
  copy to the kept file, then hidden. [without_run] the other direction, as in R3-B1
- **Two payouts on one balance:** not possible in any case we found. The first payout is in
  the file this build cannot use, and its balance is never merged. A balance that has
  the payout also has its receipt in the ledger, and the ledger refuses the same
  event twice. What the bug did was to give the run back.

### R4-M1 – a listener could save in the middle of a load

- **Cause:** `warning` was sent before the run was installed.
- **Correction:** see "Listeners". [listening], [callbacks]

Found on the way: the three copies were read twice during one load, so a file that came
or went in between could be judged from one look and used from the other.

## Test results

Godot 4.5.1.stable.official.f62fdbde1, headless, a new `XDG_DATA_HOME` per script.
48 of 48 scripts pass, without script or parse errors. They ran without the right to
pass over file permissions. As root the permission cases in `test_unreadable.gd` cannot work,
and print `SKIPPED`.

- `test_unreadable.gd`: 68026 checks, 0 failures.
- `test_continuity.gd`: 36509 checks, 0 failures.
- `test_transactions.gd`: 44068 checks, 0 failures.
- `test_permanence.gd`: 30753 checks, 0 failures. It was 29763 on `120127b`: renumbering
  adds writes to stop at. The table below is from `120127b`.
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

| Case in `test_transactions.gd` | Checks | Failures now | Failures on `120127b` |
|---|---|---|---|
| last_boss | 110 | 0 | 16 |
| last_retries | 506 | 0 | 148 |
| last_faults | 255 | 0 | 37 of 254 |
| last_stops | 1181 | 0 | 0 |
| endings | 22 | 0 | 13 |
| rooms | 20 | 0 | 9 |
| history | 755 | 0 | 237 |
| money | 1234 | 0 | 250 |
| extremes | 13986 | 0 | 446 |
| extreme_stops | 25752 | 0 | 0 of 13872 |
| unconfirmed | 195 | 0 | 18 |
| slots | 21 | 0 | 1 |
| evidence | 17 | 0 | 13 |
| notices | 14 | 0 | 7 |

`last_stops` and `extreme_stops` pass on `120127b` too: a killed process was handled there,
ordinary errors were not. `last_faults` stops early on `120127b`, because that code keeps
no original for a missing roster.

| Case in `test_unreadable.gd` | Checks | Failures now | Failures on `8129a16` |
|---|---|---|---|
| copies | 34888 | 0 | 1248 of 34492 |
| states | 346 | 0 | 4 |
| evidence_files | 4792 | 0 | 434 of 4684 |
| evidence_stops | 20832 | 0 | 130 |
| without_run | 4957 | 0 | 154 |
| answers | 141 | 0 | 35 |
| listening | 1579 | 0 | 43 |
| callbacks | 243 | 0 | 18 |
| permissions | 144 | 0 | 48 |
| game | 104 | 0 | 37 |

34 safeguards of the fifth correction were removed one at
a time, and the 55 of the earlier ones again. Those that survived the first
rounds were gaps in the tests and got cases, or a guard that existed twice and was
removed. Two of the 89 still survive, and neither is a gap. Treating an unreadable
copy as missing is stopped by the comparison with the folder: without both, 37 checks
fail. Sending a warning before the state is updated no longer matters, since warnings
wait until the commit is over.

| Case in `test_continuity.gd` | Checks | Failures now | Failures on `345d55a` |
|---|---|---|---|
| new_runs | 3357 | 0 | 546 of 3279 |
| new_run_stops | 13140 | 0 | 762 |
| new_run_faults | 4364 | 0 | 106 |
| ended_runs | 15120 | 0 | 0 |
| later_builds | 16 | 0 | 10 |
| smith | 88 | 0 | 16 |
| smith_faults | 28 | 0 | 2 |
| listeners | 210 | 0 | 8 |
| signals | 4 | 0 | 0 |
| unknown | 80 | 0 | 17 |
| victory_receipts | 63 | 0 | 7 |
| rosters | 39 | 0 | 11 |

`signals` and `ended_runs` guard what was right already. 25 safeguards of the fourth
correction were removed one at a time. Five survived the first round and got tests. Now a
case fails for each, and also for the thirty below, which were run again.

Thirty safeguards of the third correction were removed one at a time in copies. A case
failed every time. The first round had four survivors. Three were gaps and got tests, the
fourth was a guard that existed twice and is now in one place.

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
| `persistence/test_continuity.gd` | – | new, pass | – → 0 |
| `persistence/test_integrity.gd` | pass | pass | 42 → 0 |
| `persistence/test_recovery.gd` | new | pass | – → 0 |
| `persistence/test_permanence.gd` | – | new, pass | – → 0 |
| `persistence/test_transactions.gd` | – | new, pass | – → 0 |
| `persistence/test_unreadable.gd` | – | new, pass | – → 0 |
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
failed. Reload before retrying." for the settlements it blocks. `test_transactions.gd`
prints the warnings of the storage errors it causes.
`test_unreadable.gd` has one line with `ERROR: Could not create directory`, from the engine. The
case needs a folder that cannot be made.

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

- Every write of an ending: failed, unverified, or stopped at eight lengths.
- A victory on a full disk (2 MiB tmpfs, by hand), then freed and paused.
- Stops at every write of a recovery and of a settlement, see B2.
- Stops at 17 points of a commit, twice each: truncated and complete journal, before and
  after the backup, before and after rename. The balance is paid exactly once.
- `save.pending`, `save.bak`, quarantine and refused paths that cannot be written.
- A full disk (256 KiB tmpfs, run by hand, not in the suite) during quarantine,
  recovery and an ordinary commit. The existing files stayed identical.
- Application pause (`test_save.gd`, `test_campaign.gd`).
- Files and folders that refuse access, with the real permissions of Linux.

**No Android device or emulator was used.** Still to be done by hand on a device:

1. Update from an installed 0.9.1 with a saved run. Check balance and Continue.
2. Force-stop during combat, right after a purchase and at a route fork.
3. Send the app to the background in the same places.
4. Fill the storage, start with an unusable run, read the notice, free space, retry.
5. Restart the device shortly after a save.
6. If the device is rooted or an emulator: take the read permission from `save.pending` or
   the folder, start, read the notice, give it back and choose Try again.

## Known limits

- `flush` hands data to the system. A power failure before the system writes it
  cannot be excluded.
- If the newest copy is unusable, its progress is not merged into the older one. It is
  kept in `save.refused.*`. That includes the payout of a run that ended there.
- While the result of a run is waiting, the balance on screen includes it. If the game is
  closed then, the last room has to be played again.
- Runs that an earlier build set aside because of R3-B1 are not brought back. They are in
  `run-quarantine.*`.
- A player who used a generic reward called `victory` in such a build gets that amount, not
  the one of the campaign, when the run is won. No release has used that name.
- A file that can **never** be read again, for example on a broken part of the storage,
  keeps the save closed if it is one of the three copies, or a kept file that may end the
  run in the save. Nothing can tell whether it is newer, so the game does not choose. The
  player can only try again, or move the file away by hand. A file that can be read and is
  damaged does not do this.
- If all copies are really damaged the save stays closed, as before.
- A file in an intact state whose storage returns the same wrong bytes twice counts as damaged.
- A read that ends early with an error was not provoked in a test, only a file that is
  longer than its length. Both take the same way in the code.
- `UNKNOWN` is settled by a reload. Until then the player can only restart.
- If the first save of a damaged profile is the only copy, lost characters and statistics
  cannot be restored. The original is in `save.account.*`.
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
