# Optional chambers in Godot 4.5.1

## World generation

Keep graph construction in World. On stable main, Rules.describe(world, index)
selects one combat room per stage at local graph depth 0 or 3. No new edge
or campaign requirement is created. The room remains resolved during the
excursion. To control placement, set room.exploration_site to a boolean
on each candidate combat room, including false on unselected candidates.
Keep room_id, graph indices, and selection stable on replay. The controller
assumes a 1120 wide combat room, floor 300, and no supply interactions.

- Preload res://exploration/rules.gd as Rules.
- Rules.register(run_seed, node_index, room_id, biome, progression_depth)
  returns {id, seed, depth, kind, clue, x} or {} for an unsupported biome
  or depth. Inputs support IDs 1–8 and frozen_bastion, ember_depths,
  forsaken_cathedral and hollow_realm for 5–8. Names and numbers do not
  affect rarity. Rules.describe counts stage transitions in history starting
  at one. Update that adapter if a future route revisits stages.
- Rules.discovered(site, feet, striking) evaluates the marked wall, passage,
  high seal or floor switch. Only evaluate after clearing the host room.
  Keep x and clue out of the map. Show routes via world.routes() after clear.
- Rules.NAMES and TASKS share indices with site.kind. Indices 0–5 are
  Survival, Precision, Agility, Elite, Endurance and Relic. Index 6 is a cache.

## Campaign and combat

Persistence campaign mounts chamber.gd once. Call bind_room() after load_room()
including restore, tick(delta) after combat accounting on living frames,
and paint() during host drawing. The entry button calls begin() after the
discovery message. Walking away retains the ordinary exit. Entry spends one
attempt. An interrupted attempt returns to the cleared host room on reload.
Agility resets on red or a fall and permits leaving via the left edge.

While chamber.active, skip route resolution, ordinary deaths in field.slain,
equipment drops, travel and transaction polling. Keep player death settlement
and ordinary combat effects. Use chamber.wave_id for delayed target IDs.
Registry.spawn supplies existing enemies. Stages without registered packs
use guard and archer. The traversal adapter uses the host Rect2 platform list
and art.set_platforms. The red pulse resets the course without damage.
Field.action checks blocks_healing() for Endurance.

progress() checks waves, platform landings, rune order or chest proximity.
claim() requires a living active player, spent receipt, clear field and final
step. Rules.reward(site, flawless, progression) previews gold, ward and item
without advancing global streams. Only Elite and Endurance roll gear at 25%.
Loot.roll uses stage depth capped at the fourth existing table. Precision
adds six gold for zero damage taken. Relic grants the existing nonstacking
iron ward. No permanent currency is minted.

## Receipts

World.exploration is a dictionary keyed by secret/<node>/<room_id>.
Checkpoint.capture copies it. Checkpoint.prepare calls Rules.valid against
the reconstructed route. Checkpoint.apply restores it before room binding.
Absence in 0.8 saves means empty. Rules.advance checks monotonic transitions
from absent to found to spent to claimed. Claimed means completed and paid,
including the opened cache. SaveService._capture adds the run-prefixed
profile.claims key, statistics and wallet or dropped item in one commit.
Do not call claim_reward separately. Invalid snapshots keep the prior save.
Training never mounts the controller. Archivist reads secrets_found,
secret_categories and trials_won directly from profile.statistics.

## Verification

Run from the project root after a Godot 4.5.1 import.

    godot --headless -s exploration/test_exploration.gd
    godot --headless -s exploration/test_sanctuary.gd

The first test drives the actual campaign with simulated kills and landings.
The second uses the release router with an isolated save directory.
