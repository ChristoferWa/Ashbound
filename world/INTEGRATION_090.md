# Ashbound 0.9.0 world contract

## Choosing a route

The shared Gatehouse in the Citadel leads to the first fork. Choose one
branch in each of four acts. Boss exits lead to both branches of the next
act. Both final bosses end the run. There are 16 biome sequences.

| Act / progression depth | First destination | Alternate destination |
| --- | --- | --- |
| 1 | 1 · fallen_citadel | 5 · frozen_bastion |
| 2 | 2 · hollow_sewers | 6 · ember_depths |
| 3 | 3 · ashen_woods | 7 · forsaken_cathedral |
| 4 | 4 · forgotten_crypt | 8 · hollow_realm |

Each branch has an entry fight and a patrol/elite choice. The patrol leads to
a seeded supply room. Clearing the elite gives both supply options. Pick a
climb or a passage after supplies. Climbing permits a shortcut straight into
the challenge. The ordinary approach offers a rest or a challenge. Both
lead to the boss. The route UI calls secret entrances **Passage** and never
reveals their location.

The 25–29 encounters take an estimated 1,865–2,365 seconds (31–39 minutes)
with the planning weights in Run.TIMING. These include travel, use no
gameplay timer and still need tuning from measured play sessions.

## Model API

```gdscript
const Run = preload("res://world/run.gd")
var model = Run.new(run_seed)
# Attach consumers before the first enter().
model.room_entered.connect(build_room)
route_map.bind(model)
route_map.route_selected.connect(model.travel)
model.enter()
```

This example is for standalone use. The shipped host already owns spawning
and routes. Its map calls `_travel(destination)` to load and checkpoint
the new room. Never add a second spawner or call travel directly on a live
campaign. Call `resolve(node_id)` once after clearing the current node.
Repeated resolutions, stale nodes, return trips and premature exits fail.
Only a final boss emits `completed`. Use the host's map layer, which remains
active while paused. At 640×360 each of up to two buttons is 62 pixels tall.

- `world/run.gd` exposes `graph` (read-only by convention), `current` and
  `history` (node indices, beginning at 0). Each graph element is
  `{room: Dictionary, depth: int, next: Array[int]}`. Local map column
  `depth` runs from 0 to 6, with -1 for the shared gate. It is never a loot tier.
- `room()` and `room_entered(room)` provide deep copies. On entry the model
  then emits `enemies_requested(units, biome_id)` or
  `economy_requested(kind, position, biome_id)`, followed by `routes_changed`.
  These signal IDs are identities. Obtain difficulty from `progression_depth()`.
- `routes()` lists valid node indices only after resolution. `destinations()`
  returns their ordered descriptors with `node`, `biome_id`, `biome_key`,
  `progression_depth`, `room_id`, `encounter_type` and `risk` (Safe,
  Standard, High or Extreme). Call `travel(destination)` with the node index.

## Room descriptors

`rooms/catalog.gd` exposes `Catalog.biome(id)` for the 104 templates.
`Catalog.KEYS[id - 1]` and `Catalog.NAMES[id - 1]` resolve the key and title.
The first 36 rows are shared with the legacy loader. Additions are in
`rooms/expansion.gd`. All positions are in world pixels from the top left.

| Field | Type and meaning |
| --- | --- |
| biome_id, biome_key | One-based integer 1–8 and stable string from the table |
| progression_depth | One-based act 1–4, also returned by host.reward_depth() |
| room_id | Globally unique string template ID, used for economy and relic receipts |
| room_seed | Integer on generated rooms. First randi() of a private RNG seeded with run_seed XOR room_id.hash(). Give each feature its own local stream. |
| encounter_type | combat, elite, treasure, merchant, rest, boss, vertical, secret or challenge |
| width, ground_y | Integers 1120 and 300 for the current host |
| platforms | Array of one-way Rect2 ledges. Rect top is the walkable surface. The ground stays continuous. |
| spawn_points | Dictionary with player and interaction Vector2 positions |
| enemies | Array of dictionaries with archetype (hollow_guard, ash_archer, ash_stalker or executioner), position (Vector2) and rank (normal, elite or boss). Array index is the stable spawn slot. |
| hazards | Array of dictionaries with type (string), bounds (Rect2), period and active_seconds (seconds). Runtime trap definitions supply actual timing. |
| features | Dictionary with optional vertical (bool), secret_entrance (Vector2 on the highest ledge), challenge (room ID) or boss (biome key) |
| exits | Array of physical Vector2 exit positions. The shared exit opens the map for alternative destinations. |

## Other content owners

- Environment rendering receives a zero-based index. Append new entries to
  EnvironmentArt.NAMES in numeric ID order. Until installed, the corresponding
  existing Crypt, Sewers, Citadel and Woods scenes provide fallback artwork.
- Enemy and boss owners can register `Registry.BIOMES[id]` with a numeric
  `boss` and an `archetypes` dictionary mapping role strings to numeric kinds.
  Keep Registry.spawn, visuals, statistics/ledger.gd species and boss lists,
  Archivist bestiary grouping and ability boss filters aligned when adding
  kinds. The current host uses existing rosters for unregistered identities.
  Boss replacements for 5–8 currently use Hydra, Stag, King and Executioner.
- Hazard owners can register ice_fall, lava_vent, pendulum and void_rift in
  Trap.DEFINITIONS. Existing trap types are used until those are available.
  Traversal, secret and challenge consumers can read features from the current
  room. This branch supplies reachable ledges, optional routes and formations.
  Secret interaction and challenge-specific rules belong to those consumers.
- Keep existing per-room receipts. New rewards should be keyed by run ID,
  room ID and a stable event ID. Never pay on scene entry or map refresh.

## Compatibility and saves

The save envelope remains unchanged. Missing `world_version` means generator
1 (0.8.0). It uses Catalog.legacy, original RNG order, node indices, edges
and original descriptor shape. For legacy rooms use biome_id as the act,
derive the string key from KEYS, and treat missing features as empty.
Generator 2 writes world_version and progression_depth. Checkpoint.prepare
validates version, seed reconstruction, entire stored route, transitions,
cursor, room identity, act and inventory before mounting the prepared world.
Unsupported versions and mismatches fail validation. Never substitute a
fresh graph. Keep both generators immutable once shipped. Version future
topology, catalog or seed changes separately.

Host `biome` and checkpoint `biome` remain numeric identities. Pass
`campaign.progression_depth()` to loot rolls, economy, shops, chests,
shard events and statistics. The existing reward receipt IDs boss/N,
clear/N and elite/N use the act. The fourth act alone permits legendary
rolls, in the Crypt or Hollow Realm. `deepest_biome` continues to mean
deepest act reached for character unlocks. Save IDs, ability clocks,
character selection, relic state and inventory are owned by the existing
persistence services.

## Verification

Run from the root with Godot 4.5.1. Use a disposable user-data directory
for the existing departure test because it opens the release router.

```sh
godot --headless --import
for test in world/test_run world/test_expansion world/test_checkpoint_090 world/test_map \
  persistence/test_save persistence/test_campaign progression/test_progression \
  abilities/test_abilities characters/test_characters relics/test_relics release/test_departure
do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless -s "$test.gd" || exit 1
done
```
