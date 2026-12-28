# Ashbound 0.5.0 equipment

This module is opt-in. The prototype still uses its existing combat and drops.

## Balance

Each successful loot opportunity generates one item. All seven templates have equal odds. The caller controls how often opportunities occur. Use a one-based biome ordinal, independent of room and kill count. Unknown or negative progress uses the first row.

| Biome | Common | Uncommon | Rare | Epic | Legendary |
|---|---:|---:|---:|---:|---:|
| 1 | 80% | 20% | 0% | 0% | 0% |
| 2 | 62% | 32% | 6% | 0% | 0% |
| 3 | 50% | 35% | 13.5% | 1.5% | 0% |
| 4+ | 45% | 35% | 17.5% | 2.4% | 0.1% |

Reserve biome 4 for late runs. Ten eligible rolls give about a 1% chance of at least one legendary. Each additional offer counts as another roll. Never reroll on menu reopen.

Common items use base stats. Each higher tier adds one step up to four, with equal odds of either style. Heavy weapons gain 6% base damage and lose 3% base attack rate per step. Swift weapons reverse those adjustments. At legendary, sustained damage rises by 1.24 × 0.88 − 1 = 9.12% before rounding. Reach stays fixed. Spears trade throughput for distance, axes favor close combat, and warhammers favor single hits. Keep fractional damage until hit resolution.

Shields can accompany any weapon. While guarding, reinforced shields add 3 points of mitigation and cost 1.5 points of movement per step. Light shields give up 1 point of mitigation to recover 1.25 points of movement. Legendary endpoints are 32% mitigation with −11% movement or 16% with full movement. Replacing a slot discards its old effects. Never accumulate modifiers on the player.

## Integration

Create one generator and loadout per run. Mount the picker in a dedicated panel under a CanvasLayer. For example, in a future controller:

```gdscript
const Loot = preload("res://items/loot.gd")
const Equipment = preload("res://items/equipment.gd")
const Picker = preload("res://ui/equipment_picker.gd")
var loot: Loot
var gear := Equipment.new()
var picker := Picker.new()

func start_run(run_seed: int) -> void:
    loot = Loot.new(run_seed)
    gear = Equipment.new()
    gear.equip(Loot.catalog[0].duplicate(true))
    if not picker.get_parent():
        $EquipmentPanel.add_child(picker)

func offer_drop(biome: int) -> void:
    picker.present(gear, [loot.roll(biome)])
```

Connect gear.changed(slot, item) to refresh combat and visuals. Read item.stat("damage"), item.stat("reach") in pixels and 1.0 / item.stat("speed") in seconds for weapons only. Map visual_id to art separately. For shields multiply incoming damage by 1 − block/100 and movement by 1 + mobility/100 while guarding. Use stat() for both. The picker shows signed differences against the same slot, using zero for empty slots. Connect picker.resolved(selected, displaced) once to close the panel and resume play. Both values are null on skip. If pausing the tree, set the panel process mode to ALWAYS.

Treat catalog resources as immutable. To add a family, duplicate a .tres, give it a unique visual_id and base stats, register it in loot.gd and update the family count test. Preserve catalog order for seed replay. Use roll() for gameplay since make_item() bypasses progression for previews and tests.

Run from the project root with Godot 4.5.1:

```sh
godot --headless -s items/test_loot.gd
```
