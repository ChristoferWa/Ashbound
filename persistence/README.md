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
| `load_profile()` | Before enabling play. A missing directory starts fresh. An unusable run is quarantined and the profile still loads. Only an unusable profile disables writes. |
| `save_profile()` | After profile purchases, unlocks, relic changes or achievement grants. The service also handles application pause. |
| `begin_run(host)` | After new-run initialization. Refuses an existing checkpoint. |
| `capture_checkpoint(host)` | After room entry, clear or a cleared-room transaction. Rejects partial kills, history rollback and dead hosts. |
| `has_checkpoint()` | Decide whether to offer Continue. |
| `restore_checkpoint(host, service.checkpoint)` | On explicit Continue with the host paused. |
| `claim_reward(run_id, event_id, shards)` | For independent permanent rewards. Use the same stable event ID on every retry. |
| `settle(run_id, outcome, shards)` | Synchronously on death or victory before showing results. |
| `clear_checkpoint()` | After explicit abandon confirmation. |

After `load_profile()`, show `quarantine_notice` to the player when it is not
empty. The release router does.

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
  whose relic state is unusable. It must not depend on slot capacity.
- Set `boss_reward_for(room_id, progression_depth)` and `reward_for(outcome, stats)`
  to pure callables returning nonnegative integer shards. Default is zero.
  Settlement awards exclude boss payouts already claimed by room ID.
  The service owns the shard balance. Do not separately credit it.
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
3. At startup validate all candidates, select the highest valid generation,
   promote a winning journal and repair stale backup data. Settlement
   records the reward, statistics, run ID and empty checkpoint together.
   A precommit interruption leaves the old boundary playable. A postcommit
   interruption cannot apply the same award twice.
4. Unknown newer versions block loading and writing. If all copies are bad,
   retain the files for recovery. Never call reset or delete files as an
   error fallback.
5. Validation is strict when writing and tolerant when reading. Reading
   needs a usable profile only. The newest usable profile always wins, also
   when an older copy holds a healthier run.
6. If an older copy has to take over from an intact newer one, the newer
   one is first copied to `save.refused.*`.

### Files

| File in `user://ashbound/` | Contents |
|---|---|
| `save`, `save.pending`, `save.bak` | The live transaction, as above. |
| `run-quarantine.g<generation>.<hash>` | One run that could not be continued: `run` exactly as stored, `reason`, `time`, and the save `version` it came from. |
| `save.v<N>.g<generation>.<hash>` | The complete save as it was before format N was upgraded. |
| `save.refused.g<generation>.<hash>` | An intact save whose profile this build could not read. |

All use the same digest format. The game never reads the last three back and
never deletes them. They must be stored before the save itself is replaced. If
that fails, `commit` returns false and the original save stays in place.
Repeating the same load reuses the same file.

### Run quarantine

A run is quarantined when its map, room, items, economy, ability, relics,
receipts or any other part fails validation, or when it was already settled.
The profile then loads with no active run. Quarantine is not a death or an
abandon: it adds nothing to statistics, pays nothing and does not settle the
run ID. Shards already claimed during the run stay in the profile.

### Formats

`persistence/migrations.gd` holds one numbered step per format. Steps run in
order on the data in memory. The file changes at the next normal save.

| Format | Written by | Step to the next format |
|---|---|---|
| 1 | Development builds before 0.7.0 | `shards` becomes `ash_shards`, `run` is added. |
| 2 | 0.7.0 through 0.9.0 | The account records what each upgrade cost (`prices`) and any `adjustment`. |
| 3 | This version | |

A format 3 account (`profile.progression`, its own `version` 2) balances as
`claims - prices - relic_spending + adjustment = balance`. Step 2 uses the
prices frozen in `PRICES_THROUGH_090`. When an old balance does not match that
history, the player keeps the balance and `adjustment` stores the difference.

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
  loadout slot. It becomes active again if the ID returns. No shards are
  refunded. Never reuse a retired ID for something else.
- **Retiring a character:** its unlock also stays in the save.
- **Retiring an item or changing a room ID, edge or generator:** active runs
  that use it are quarantined. Add a new `world_version` instead of changing
  generator 1 or 2. `test_integrity.gd` compares both with hashes computed by
  the 0.8.0 and 0.9.0 releases.

### Known limits

- 0.9.0 and older refuse a format 3 save and leave it untouched. To go back,
  rename the matching `save.v2.*` file to `save` and remove `save.bak` and
  `save.pending`. Progress made since the upgrade is not in that file.
- Quarantined runs cannot be resumed from inside the game.
- If a relic slot upgrade is retired, a run that uses more relics than the
  remaining slots is refused by Continue. The run stays saved and can only be
  abandoned.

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
```

`test_integrity.gd` also opens the release scene on `user://ashbound/` and
skips that case if the directory exists. Set `XDG_DATA_HOME` to an empty
directory to include it. Script errors in its output are failures too.

For Android QA, background and force-stop during combat, after buying,
at a route fork and during results. Confirm the entry snapshot, sold flags,
one-time rewards and unchanged control layout after relaunch.
