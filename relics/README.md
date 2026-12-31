# Passive relics for Ashbound 0.7.0

This is an opt-in module for 0.6.1. The campaign, save format and input bindings are unchanged. The host owns the progression wallet and decides when to enter combat. There is no progression service on the 0.6.1 branch. Supply its authoritative flags and a synchronous shard debit when connecting this module.

## Profile and selection

Create one service per profile. No autoload is required. Add the panel to a full-viewport pre-run CanvasLayer at the game's 640 × 360 design size. It uses original pixel stamps from assets/relics/icons.gd and the merchant panel palette.

```gdscript
const Relics = preload("res://relics/service.gd")
const Adapter = preload("res://relics/adapter.gd")
const RelicPanel = preload("res://ui/relic_panel.gd")
var relics := Relics.new()
var panel := RelicPanel.new()

var pending_seed: int
var active_profile: Dictionary

func mount_panel() -> void:
    $PreRunLayer.add_child(panel)
    panel.purchased.connect(_save_purchase)
    panel.confirmed.connect(_begin_selected)

func choose(profile: Dictionary, flags: Dictionary, debit: Callable, run_seed: int) -> void:
    if not relics.import_state(profile.get("relics", {"version": 1, "owned": []})):
        return
    active_profile = profile
    pending_seed = run_seed
    relics.sync_progression(flags)
    panel.open(relics, debit, gear.active_effects())

func _begin_selected(ids: Array) -> void:
    if relics.begin_run(ids, pending_seed):
        start_run(pending_seed)

func _save_purchase(_id: String) -> void:
    active_profile["relics"] = relics.export_state()
    # Persist this profile and the updated wallet in the same transaction.
```

Mount once. The debit callback must not re-enter the service. It returns true only for a successful deduction. A purchase is permanent even if selection is cancelled. The panel only edits a draft. Confirmation is revalidated by begin_run. An empty loadout is legal. The host should hide the panel before enabling combat.

* **Profile** — export_state() contains only schema version and owned IDs. import_state(data) replaces this snapshot atomically on success. A fresh service has zero slots. Pass a dictionary of booleans to sync_progression. Only relic_slot_1 unlocks the first slot. Both relic_slot_1 and relic_slot_2 are required for two. Profile data cannot grant slots. IDs that are no longer in the catalog stay in the snapshot but are inactive: owns() is false and they cannot be equipped. inactive() lists them. Bought upgrades that left the progression catalog go in the optional flags.retired array: they add no slot for new runs, but a saved run may still use the slots it started with. can_restore_profile(data) checks a payload without changing anything.
* **Run** — begin_run(ids, seed) rejects duplicates, unknown or unowned IDs, excess capacity and a second start. Slots, unlocks, imports and selection stay locked until end_run() on death, abandonment or victory. Never end the run on travel, equipment changes, a pause or checkpoint save.
* **Save service only** — restore_profile(data) also restores the selection. run_slots lets a saved run finish with the slots it started with when the purchase history is lost. It never adds a slot to a new run.
* **Checkpoint** — store checkpoint() separately with the world snapshot between completed simulation steps. On a fresh service import the profile, sync flags, then call restore(checkpoint_data) instead of begin_run. A failed restore returns false. Never silently reroll a failed checkpoint. Preserve room IDs and enemy order. The snapshot includes the equipped IDs. One that has left the catalog keeps its place by name, but has no effect, is not in loadout() and needs no slot. It also includes all timers, target IDs, pending poison, chest history, gold remainder, charges and exact signed RNG state as text. Use trusted saves. The service validates structure and bounds but cannot prevent an external save rollback.

## Host hook order

1. **Room setup** — after world/campaign.gd load_room finishes spawning, build by_id = Adapter.index_room(data.room_id, enemies). Use the same room ID and spawn index for each lookup. Rebuild on travel. Use unique room IDs throughout a run. Discard missing secondary targets. Do not assign delayed hits to replacement spawns.
2. **Clock** — inventory/run.gd _simulate, after the freeze/death/win guard and before effects.tick_status_effects or the HP snapshot, call Adapter.apply_secondary(by_id, relics.tick(delta)) exactly once. Use gameplay seconds. In enemies/combat_adapter.gd multiply the delta passed to brain.tick by relics.speed_factor(id) only while in APPROACH. Preserve attack warning, recovery and hazard clocks.
3. **Attack** — keep gear.stats, riposte, fury, weapon normalization and all combo vectors in inventory/run.gd unchanged. In combat/hits.gd resolve, immediately after each target passes reach/facing checks and before HP subtraction, use the following per-target sequence. Recompute from base_damage for every target. Apply the same rule to the existing slam. No roll on a miss.

```gdscript
var context := Adapter.impact(by_id, id, game.hp)
var modified := relics.modify_attack({"damage": base_damage}, context)
var hit := roundi(modified.damage)
enemy.hp -= hit  # replaces the existing subtraction
context.damage = hit
receipts[id] = relics.commit_hit(context)
```

4. **Connection** — retain direct kills at the original subtraction, before any status or lightning pass. In inventory/run.gd keep the existing pre-affix target list. For each receipt run the existing effects.on_hit(self, target, true) once. Record the first surviving enemy actually hit by the chain inside items/effects.gd on_hit (after other.hp is decremented), or supply an empty arc ID. Do not infer a chain from the equipped item. Call Adapter.connected(by_id, receipts[id], receipts[id].damage, arc_id), then relics.on_hit with its result. Buffer the returned events until all direct targets and equipment effects finish. Apply once with Adapter.apply_secondary. Clear the frame's receipts. For a single-target host without a deferred pass, on_hit commits automatically if no receipt was supplied.
5. **Kills** — only for a recorded direct lethal hit, after normal equipment kill handling, add relics.on_kill({"source": "direct", "hp": hp, "maximum": 100}) to current HP once. Use HP after Harvest. Do not call it from the generic campaign death scan, status deaths, lightning kills or the drop and pickup paths. Retain the campaign's dead and rewarded guards.
6. **Defense** — inside inventory/run.gd hurt_player alongside effects.on_parry after perfect parry confirmation, call relics.on_parry({"perfect": true}). In combat/game.gd hurt_player after the campaign ward, flask cancellation, immunity check and shield calculation, pass non-parried positive damage through relics.on_damage({"hp": hp, "maximum": 100, "damage": amount, "blocked": blocked}). Set blocked only when a shield actually reduced the amount. Use its return value in the existing super call. At 1 HP a saved lethal hit returns zero. Keep ordinary hit recovery and grant no additional immunity. Never call this hook on a rejected hit. No changes are needed to Flask.advance, charges, refill or transition healing.
7. **Dodge** — in main.gd perform, only in the accepted dodge branch, replace the assigned 0.7 with relics.dodge_cooldown(0.7). Never modify the shared timer each frame, parry cooldown, travel or invulnerability.
8. **Run rewards** — in economy/run.gd collect, only in the currency branch, add relics.gold_bonus(drop.kind, drop.count) to the original gold credit before consuming the drop. In open, after marking a chest opened, add relics.chest_bonus(room + "/" + id) directly to run gold. Do not mint another pickup, process a bonus twice, or send either bonus to permanent progression.

## Balance

The catalog stores display names, descriptions, trigger labels, synergy hints and prices. All IDs are stable. Costs below are in permanent shards.

| ID | Cost | Trigger and limits |
|---|---:|---|
| ember_heart | 25 | +10% melee damage if fire was already present before contact |
| iron_oath | 35 | Perfect parry grants +18% on the next connected target within 4 s. Refresh only |
| venom_fang | 40 | Hit a poisoned target to spread weak poison to the nearest other living foe within 100 px. Three 2-damage ticks at 1 s intervals. 5 s cooldown |
| blood_pact | 35 | At ≤30% HP, deal +16% and take +15% |
| phantom_feather | 20 | Dodge cooldown ×0.92, from 0.7 s to 0.644 s |
| frost_sigil | 30 | A surviving non-boss hit for ≥25 moves at 80% during approach for 1.5 s. 5 s cooldown |
| ash_collector | 20 | +1 run gold per 10 base coins, carry 0–9 between pickups |
| last_ember | 60 | Survive one lethal hit at 1 HP per run |
| thunder_rune | 45 | First surviving chain victim takes 5 extra damage. 3 s cooldown |
| hunters_mark | 30 | +12% on consecutive hits against the same elite within 3 s. A different target breaks the streak |
| guardian_stone | 25 | Subtract 3 after shield mitigation and risk, minimum 1. 3 s cooldown |
| crimson_chalice | 50 | Direct kill below 50% HP restores up to 4. 12 s cooldown, three charges, 12 HP total |
| echo_blade | 45 | 1 in 5 eligible direct hits repeats 20% rounded, clamped to 1–6. 2 s cooldown |
| wanderers_charm | 25 | +3 run gold on each of the first three unique chests |
| glass_crown | 40 | Deal +12% but take +18% |

Relic attack percentages add, capped at +25% of affix-adjusted chain damage before rounding. Riposte ×1.2 with capped relics reaches ×1.5 before rounding. Incoming penalties add up to +33%, rounded up. Relics never change equipment resources. Only Echo Blade draws from the private seeded RNG, once per surviving direct target off cooldown in spawn order. Nearest-target ties use spawn order.

Secondary events carry source relic and secondary true. The terminal sink caps each event at 6 and leaves at least 1 HP. Weak poison belongs to the relic clock and never enters the equipment status map. No affixes, extra kills, gold, healing, hit callbacks or more events can originate from this sink. Ordinary equipment statuses retain their own damage and normal kill behavior.

## Validation

From the repository root with Godot 4.5.1 run the following.

```sh
godot --headless --import
godot --headless -s relics/test_relics.gd
godot --headless -s items/test_affixes.gd
godot --headless -s items/test_loot.gd
godot --headless -s economy/test_run.gd
godot --headless -s tests/enemy_combat.gd
```

The relic suite exercises all 105 pairs, trigger and cooldown boundaries, checkpoint replay, real equipment effects, flask independence, purchase and slot guards, and panel dimensions.
