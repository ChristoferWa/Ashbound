# Ashbound 0.7.0 • Local saves and the Archivist

## Launch

Run `godot res://persistence/demo.tscn` to try the Archivist with a mock
profile, relic charges, a seeded checkpoint and example rewards. The demo
uses only `user://archivist-demo-070/` for saves. Restart it to try Continue.
The demo seeds an empty directory once. The normal controls still own
`user://touch_controls_v2.cfg`.

`res://persistence/campaign.tscn` is the release integration scene, using
`user://ashbound/` by default. It binds the existing campaign, player,
HUD, VFX and mobile controls to a campaign subclass. Choose this scene in
the release launcher or bind `persistence/campaign.gd` to the equivalent
scene hierarchy. The 0.6.1 default entry point is unchanged. No account,
network, storage permission or autoload is needed. Use **one writer per
directory**, on the main thread.

## What Continue restores

Start creates a new random run ID independently of the world seed. Each
successful route selection commits after the destination loads and its
transition heal is applied. The service validates the full generated map
(room IDs and edges) and replays the chosen history against the seed. A
generator change that makes a replay incompatible requires a migration.
It never silently selects a different path.

- An unfinished fight resumes at spawn with entry HP, gear, bag, economy,
  flasks, RNG, relic state and statistics. Actions in the unfinished fight
  rewind together. Android pause flushes this boundary without sampling a
  half-finished fight. Partial enemy damage, projectiles, attack timers,
  temporary combat affix buffs and movement are not saved.
- Room clear commits a new safe boundary. Killed enemies stay dead, and
  ground gear, economy drops, claims, stock and RNG remain synchronized.
  Cleared-room changes to the wallet, bag, flask charges, rest, ward,
  inventory and equipment commit on the next scene frame, including
  paused merchant transactions. A pause also checks for pending changes.
  Crashing before a boundary reverts the entire uncommitted transaction.
- Each physical item carries a random `save_id` metadata value. Family IDs
  come from catalog `visual_id`. Rehydration uses only that catalog and
  restores rolled stats, modifiers and affixes. A delivered chest item is
  serialized only by its current owner. Duplicate IDs fail validation.
- The Archivist shows UTC checkpoint time and biome. Abandon needs a
  second confirmation and awards zero shards. Lifetime totals include the
  current run in the UI. Settlement merges its ledger once. Replaying a
  checkpoint rewinds the active ledger, so replayed kills cannot inflate
  lifetime totals. Weapon usage counts attack starts. Damage excludes
  overkill. Time counts active simulation milliseconds.

## SaveService API

Mount `preload("res://persistence/save_service.gd").new(directory)` as a
child before use. Connect `warning(message)` before `load_profile()`.
All operations return a boolean. Stop on failure and present the warning.
Treat `checkpoint` as read-only. The sample host handles the following calls.

| Call | When to use |
|---|---|
| `load_profile()` | Before enabling play. A missing directory starts fresh. An unusable run is quarantined and the profile still loads. An unusable profile disables writes, and so does a file that cannot be read at the moment. Signals are sent when the load is over. |
| `can_retry_load()` | After `load_profile()` returned false. True: a file could not be read and nothing was changed. Say so and offer to call `load_profile()` again, not from inside a signal. |
| `save_profile()` | After profile purchases, unlocks, relic changes or achievement grants. The service also handles application pause. |
| `begin_run(host)` | After new-run initialization. Refuses an existing checkpoint. |
| `capture_checkpoint(host, reward)` | After room entry, clear or a cleared-room transaction. Rejects partial kills, history rollback and dead hosts. The optional `reward` credits what the room paid, inside the commit. Never credit rewards outside these calls. |
| `has_checkpoint()` | Decide whether to offer Continue. |
| `restore_checkpoint(host, service.checkpoint)` | On explicit Continue with the host paused. |
| `claim_reward(run_id, event_id, shards)` | For independent permanent rewards. Use the same stable event ID on every retry. True means paid and saved, exactly once. `victory`, `death` and `abandon` are reserved for `settle`. |
| `settle(run_id, outcome, shards)` | Synchronously on death or victory before showing results. `shards` is the ledger event named after the outcome. If the campaign already paid the same amount for it, nothing is added. A different amount is refused. Credits that belong to the ending go in the optional fourth argument, a callable that runs inside the commit. False with `settlement_pending()` means that the result waits: show `settlement_notice()`. |
| `discover(ids)` | When the designs known to the campaign change. New ones are saved by the next checkpoint or ending, together with the ore they cost. |
| `clear_checkpoint()` | After explicit abandon confirmation. |

After `load_profile()`, show `recovery_notice` and `quarantine_notice` to the
player when they are not empty. The release router does.

The profile owns `ash_shards`, `progression`, `relics`, `achievements`,
`weapon_discoveries`, `statistics`, independent reward `claims` and
`settled` run IDs. Bestiary maps the registry IDs to encounter/kill
counts (zero means seen). Stable item and species IDs remain independent
of display text. Extend `statistics/ledger.gd` alongside any registry change.

### Release-integrator hooks

0.6.1 does not ship progression or relic services or a shard payout table.
Inject `progression_service` and `relic_service` before adding the campaign
scene to the tree. The standalone service exposes the same ports as
`progression` and `relics`. See `demo.gd` for executable mocks.

- Both implement `serialize_profile() -> Dictionary` and
  `restore_profile(data: Dictionary) -> bool`. Progression owns unlocks,
  relics own owned IDs and selected loadout. Empty defaults contain
  `unlocks` or `owned` and `loadout` arrays. Store immutable IDs and plain
  values. Reject unsupported payloads without mutating state. Without a
  service the existing dictionary is preserved.
- Relics additionally implement `serialize_run() -> Dictionary` and
  `restore_run(data: Dictionary) -> bool` for charges and temporary state.
  Optional `begin_run(seed)` resets them. Restore replaces state and must
  be idempotent. Check everything first: returning false must leave the
  relic state unchanged, and the host world is then left unchanged too.
  Optional `can_restore_run(data) -> bool` lets loading quarantine a run
  whose relic state is unusable. It must not depend on synchronized slots.
- `restore_profile` replaces everything, also with an empty profile. It may be
  called with an earlier `serialize_profile()` to undo a load or a reward.
- Both may implement `can_restore_profile(data) -> bool`. It must give the
  answer `restore_profile` would, from `data` alone and without changing
  anything. Loading then falls back to an older copy that is accepted, and
  restores the service only after the files are repaired. Without it a refusal
  stops the load before any file has changed.
- Set `boss_reward_for(room_id, progression_depth)` and `reward_for(outcome, stats)`
  to pure callables returning nonnegative integer shards. Default is zero.
  Settlement awards exclude boss payouts already claimed by room ID.
  If progression serializes a `balance`, it owns the shards and must have
  `grant_reward(run_id, event_id, shards) -> bool`, otherwise rewards above
  zero are refused before anything changes. Without a `balance` the profile
  owns them. Do not pay the same reward here and through a campaign hook with
  another event ID: they count as two rewards.
  Achievement conditions and progression purchases belong to their
  providers. Update the profile and call save_profile after those changes.
- The current adapter bridges 0.6.1's private economy dictionaries,
  merchant stock, both loot RNG states, equipment callback and mobile
  mode switch. Revisit these bindings when those modules expose serializers.
  User-facing settings stay independent. No save routine reads, renames
  or replaces touch configuration.

## Storage, recovery and migrations

The profile and active run are distinct dictionaries in one versioned
transaction. Binary Godot Variants preserve signed 64-bit seeds and RNG
states, Vector2 points and array keys. Object deserialization is disabled.
Files are limited to 8 MiB and prefixed by a SHA-256 integrity digest.
This detects corruption and does not provide tamper resistance.

1. Write, flush, close and reread `save.pending`. A valid newer generation
   is committed even if the process stops immediately afterward.
2. Mirror the committed generation to `save.bak` while the journal is
   intact, then rename the journal over `save` in the same directory.
3. At startup read all candidates without changing any file. If one exists but
   cannot be read, or the folder cannot be listed, stop: it may be the newest.
   Nothing is written until a later load has read it. A candidate counts
   only if the envelope, the profile **and** the progression and relic services
   accept it, every paid relic is owned, and it has kept every purchase and
   receipt of the older candidates. Select the highest such generation, then
   promote a winning journal and repair stale backup data, and only then restore
   the services. Settlement records the reward, statistics, run ID and empty
   checkpoint together. A precommit interruption leaves the old boundary
   playable. A postcommit interruption cannot apply the same award twice.
4. Unknown newer versions block loading and writing. If all copies are bad,
   retain the files for recovery. Never call reset or delete files as an
   error fallback.
5. Validation is strict when writing and tolerant when reading. Reading
   needs a usable profile only. The newest usable profile always wins, also
   when an older copy holds a healthier run.
6. If an older copy has to take over from an intact newer one, the newer
   one is first copied to `save.refused.*`, byte for byte. If that fails,
   nothing is changed and saving stays disabled. If the newer copy shows that
   the older copy's run has ended, that run is quarantined, not revived. Its
   payout exists only in the refused file. Later saves are numbered past it.
   All of this holds if the game stops anywhere on the way: until a save with
   a higher number exists, the refused file is read again at every start.
7. If no candidate is consistent, one that only lost relics it has paid for is
   repaired from its ledger. See `docs/SAVE_INTEGRITY_092.md`.

### Files

| File in `user://ashbound/` | Contents |
|---|---|
| `save`, `save.pending`, `save.bak` | The live transaction, as above. |
| `run-quarantine.g<generation>.<hash>` | One run that could not be continued: `run` exactly as stored, `reason`, `time`, and the save `version` it came from. |
| `save.v<N>.g<generation>.<hash>` | The complete save as it was before format N was upgraded. |
| `save.refused.g<generation>.<hash>` | An intact save whose profile this build could not use. |
| `save.balance.g<generation>.<hash>` | A format 3 save whose two shard balances differed. |
| `save.account.g<generation>.<hash>` | A save that had lost paid relics or its purchase history. |

All use the same digest format. The game never restores the kept files and
never deletes them. It only reads generations, ended runs and quarantine
reasons from them. Do not delete `save.refused.*` before the next save. They must be stored before the save itself is replaced. If
that fails, `commit` returns false and the original save stays in place.
Repeating the same load reuses the same file.

A save may have two lists of kept files beside `version`. `superseded` are files it came
after although their numbers are higher. `unread` are the same, but could not be read yet.

### Run quarantine

A run is quarantined when its map, room, items, economy, ability, relics,
receipts or any other part fails validation, or when it was already settled.
The same goes for a loadout that can never be equipped: more than two relics,
or more than the relic slots the player ever bought. Slots that are bought but
not synchronized yet only make Continue refuse for the moment.
The profile then loads with no active run. Quarantine is not a death or an
abandon: it adds nothing to statistics, pays nothing and does not settle the
run ID. Shards already claimed during the run stay in the profile.

If there is no room for the quarantine file or the new save, the original save
stays as it is and `quarantine_pending` is true. `quarantine_notice` then says
so instead of reporting success. Call `finish_quarantine()` before the player
spends anything or starts a run. It retries and returns true when nothing is
waiting. `quarantine_finished(message)` reports a late success.

### Formats

`persistence/migrations.gd` holds one numbered step per format. Steps run in
order on the data in memory. The file changes at the next normal save.

| Format | Written by | Step to the next format |
|---|---|---|
| 1 | Development builds before 0.7.0 | `shards` becomes `ash_shards`, `run` is added. |
| 2 | 0.7.0 through 0.9.1 | The account records what each upgrade cost (`prices`) and any `adjustment`. |
| 3 | This version | |

A format 3 account (`profile.progression`, its own `version` 2) balances as
`claims - prices - relic_spending + adjustment = balance`. Step 2 uses the
prices frozen in `PRICES_THROUGH_090`. When an old balance does not match that
history, the player keeps the balance and `adjustment` stores the difference.

The profile stores the balance twice, as `ash_shards` and in the ledger. A
missing `progression`, `{}` and `{"unlocks": []}` all mean that there was no
ledger yet: `ash_shards` becomes the opening `adjustment`. Any other payload
without a version is refused before anything is written. If both balances exist
and differ, the ledger is right. `diagnostics` and the log mention it.

To add a format:

1. Raise `LATEST`, add `_3_to_4` and its `match` line. Never edit older steps.
2. Copy any catalog value the step needs into `migrations.gd`.
3. Add fixtures written by the last release with `fixtures/make_fixture.gd`.
   Never regenerate or edit existing fixtures.

### Changing content

- **Prices and prerequisites:** edit the catalog. No migration is needed.
  Players keep what they bought at the price they paid.
- **Retiring an upgrade or relic:** remove it from the catalog. The ID stays
  in the save, inactive: `owns()` is false, it has no effect and it frees its
  loadout slot. A saved run keeps the names of its retired relics, but they do
  nothing. A run also keeps the slots it started with when their upgrade retires. It becomes active again if the ID returns. No shards are
  refunded. Never reuse a retired ID for something else.
- **Retiring a character:** its unlock also stays in the save.
- **Retiring an item or changing a room ID, edge or generator:** active runs
  that use it are quarantined. Add a new `world_version` instead of changing
  generator 1 or 2. `test_integrity.gd` compares both with hashes computed by
  the 0.8.0 and 0.9.0 releases.

### Known limits

- 0.9.1 and older refuse a format 3 save and leave it untouched. To go back,
  rename the matching `save.v2.*` file to `save` and remove `save.bak` and
  `save.pending`. Progress made since the upgrade is not in that file.
- Quarantined runs cannot be resumed from inside the game.
- A file with a damaged checksum is not copied before an older copy takes over.
  An interrupted write leaves exactly such a file.
- Continue notices a world that did not finish loading, but cannot undo it. The
  host must be discarded. Later script errors in the host are not noticed.

Godot flush and same-directory replacement provide process interruption
recovery. Complete storage loss or device power failure before OS writeback
cannot be guaranteed recoverable.

## Tests

Use Godot 4.5.1 from the repository root. Tests create random isolated
`user://test-*` directories and clean only those files. No live save is used.

```sh
godot --headless --import
timeout 30 godot --headless -s persistence/test_save.gd
timeout 30 godot --headless -s persistence/test_campaign.gd
timeout 120 godot --headless -s persistence/test_integrity.gd
timeout 120 godot --headless -s persistence/test_recovery.gd
timeout 120 godot --headless -s persistence/test_permanence.gd
timeout 180 godot --headless -s persistence/test_transactions.gd
timeout 180 godot --headless -s persistence/test_continuity.gd
timeout 180 godot --headless -s persistence/test_unreadable.gd
```

The last six also open the release scene on `user://ashbound/`. If the
directory exists, `test_integrity.gd` skips that case and the other five
fail. As root `test_unreadable.gd` skips the cases with file permissions and says so. Set `XDG_DATA_HOME` to an empty directory first. Script errors in its output are failures too.

For Android QA, background and force-stop during combat, after buying,
at a route fork and during results. Confirm the entry snapshot, sold flags,
one-time rewards and unchanged control layout after relaunch.
