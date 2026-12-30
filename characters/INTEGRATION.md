# Ashbound 0.8.0 character integration

At the Ashen Refuge, talk to the Gatekeeper, open **Characters**, tap an unlocked row and return to the Gatekeeper to depart. The chosen character appears beside Characters. While a checkpoint exists, the roster is view-only. Resume the run or settle it through the existing flow to change characters.

## Character IDs and balance

Every character starts with the common shield. The inventory, loot pool, equipment requirements and combat chains remain shared. Character unlocks cost no shards and grant no cumulative stats.

| Stable ID | Requirement | Common weapon | Passive |
|---|---|---|---|
| vanguard | Default | Longsword | Bulwark subtracts 1 from a positive guarded hit after shield mitigation, minimum 1. Perfect parry removes 0.10 s of remaining action cooldown, minimum zero. |
| shade | 50 lifetime enemy defeats | Daggers | Viper multiplies dodge cooldown by 0.94. Ground combo step 2 poisons. Every direct hit against an already poisoned target is a deterministic critical hit for 110% damage. |
| ashweaver | Defeat the Executioner | Spear | Kindle ignites on grounded combo openers. Direct hits deal 106% against targets with fire, bleed or poison, once regardless of status count. |
| revenant | Reach biome 3 | Greatsword | Defiance activates at 1–35 HP on the 100 HP scale. Deal 112% direct damage and receive 110% damage, including guarded hits. |

Status applications use the existing effects clock. New poison lasts one tick (2 damage after 1 s), fire one tick (2 after 0.5 s). A passive never refreshes or shortens an existing status. Matching equipment can still apply full duration. Impact bonuses read pre-hit statuses and round to nearest integer before relics. Incoming vulnerability rounds up. Character effects do not roll RNG, replace hit resolution or grant extra damage events, rewards or immunity. No temporary character state needs checkpointing.

## Service API

Use the IDs above verbatim in ability and artwork tables. The live campaign exposes `game.character.id()` after new-run setup or successful resume. Read that ID on each departure and resume. During the initial scene setup the runtime still has its safe Vanguard default. In the sanctuary use the profile service.

```gdscript
const Characters = preload("res://characters/service.gd")
var roster := Characters.new()
roster.read_profile(saves.profile)
var id := roster.selected_id()
var details: Dictionary = Characters.ROSTER[id]
var passive := roster.modifiers()
var starter := roster.starting_equipment()
```

| Method | Contract |
|---|---|
| available(), unlocked() | Return stable IDs for the entire roster and the earned subset. |
| read_profile(profile) | Read the optional characters section and evaluate the existing statistics immediately. |
| evaluate(stats) | Add newly earned IDs and return those gains. Repeated evaluation is idempotent. |
| progress(id) | Return a count capped at the character's goal. Permanent unlocks display full progress. |
| selected_id(), modifiers(), starting_equipment() | Return the selected string ID, a copy of the modifier values and the starter weapon and shield visual IDs. |
| choose(id, active_run) | Validate a local draft. For an actual player choice call saves.select_character(id) so the live checkpoint is checked and the result saved. |
| serialize(), restore(data, stats) | Export or restore the character section alone. Pass the lifetime ledger separately. |

The optional profile field has the form `{"characters":{"selected":"shade","unlocked":["vanguard","shade"]}}`. Missing or invalid selections default to Vanguard. Loading a 0.7.2 profile requires no write. The next ordinary commit records the roster. Save version 2 and the checkpoint schema are unchanged. During an active run the committed selection is immutable, so the profile identifies the checkpoint character. Legacy checkpoints resume as Vanguard with their exact stored loadout.

Counters come from statistics.enemies_defeated, statistics.bestiary.executioner and statistics.deepest_biome. The first boss requires a kill, not just a bestiary sighting. Statistics become permanent when Ledger.merge settles a death, victory or abandonment. The roster never adds pending run counters a second time.

## Shared integration points

* **hub/refuge.gd** adds the Gatekeeper's Characters entry, opens the existing scrollable panel with character rows, and returns to the Gatekeeper on dismissal. The standalone preview service can omit the characters key.
* **release/refuge_service.gd** adds Selection.snapshot to the refuge state and routes character-prefixed actions to the save service after the existing availability and checkpoint checks.
* **persistence/save_service.gd** calls Characters.record_unlocks on the validated candidate copy before store.commit. select_character checks availability, current checkpoint and unlocks, then commits a detached candidate. Its commit skips re-exporting unrelated live progression and relic services, preserving the saved payloads. Normal commits retain their original export behavior. A failed write leaves the live profile untouched.
* **persistence/campaign.gd** binds the runtime after resetting a fresh run and before the first checkpoint. runtime.equip_start swaps the placeholder through the existing Pack and discards the displaced placeholder. Resume binds only the passive after restoring equipment. The existing relic_impact hook applies character damage, delegates the original relic calculations to _relic_hit, then applies short statuses to surviving grounded combo targets. relic_parry, relic_damage and relic_dodge compose the character modifier before their existing relic logic.

No router, campaign scene, world generator, controls, equipment catalog, Android configuration or version changes are required.

## Verification

Run from the root with Godot 4.5.1. Use a disposable user directory for the release departure test because it opens the actual router.

```sh
godot --headless --import
godot --headless -s characters/test_characters.gd
godot --headless -s persistence/test_save.gd
godot --headless -s persistence/test_campaign.gd
godot --headless -s hub/test_refuge.gd
HOME="$(mktemp -d)" godot --headless -s release/test_departure.gd
```
