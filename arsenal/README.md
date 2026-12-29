# Advanced arsenal · 0.7.0

This feature runs in the default campaign on 0.6.1. The project version and release workflows are unchanged.

![Weapon carry and mirrored strike poses](weapons.png)
![Shields and rarity accents](tiers.png)
![Executioner's Blade winding up alongside the skeleton's attack warning](windup.png)

## Discovering equipment

Open **Pause → Inventory → Blacksmith**. Each offer spends run ore on one design. Discovery affects future enemy rolls, ungenerated merchant stock and newly generated treasure. No item is awarded, no rarity is chosen at discovery, and existing chests, stock, drops and equipped items stay as they were. A fresh profile still starts with Greatsword and Shield and draws from the seven original templates.

![Blacksmith in the inventory](forge.png)

The two groups are independent. Set both flags to enable the entire extension. A single discovery bypasses its group requirement only for that design.

| Snapshot flag | Included stable IDs | Individual ore cost |
|---|---|---:|
| Weapon Discovery · `weapon_discovery` | `rapier`, `scythe`, `twin_axes`, `buckler` | 3 |
| Advanced Arsenal · `advanced_arsenal` | `halberd`, `flail`, `executioner`, `heater`, `tower` | 5 |

## Integration

The campaign inherits `set_progression(snapshot)` and the `progression_changed(snapshot)` signal. Supply a dictionary of booleans and an array of stable string IDs. Set it before adding the scene to the tree to cover the first generated room.

```gdscript
var game = preload("res://main.tscn").instantiate()
game.set_progression({
    "weapon_discovery": true,
    "advanced_arsenal": false,
    "discoveries": ["flail"],
})
game.progression_changed.connect(on_progression_changed)
add_child(game)
```

The host owns cross-launch storage. Save the emitted snapshot in the profile adapter and inject it again on load. This branch keeps discoveries through run resets within the same game instance. It does not write saves. Supplying an empty snapshot restores the base pool. Snapshot input and signal output are copied. Avoid calling the setter again inside the signal handler.

- `Loot.new(seed, snapshot)` and `loot.set_progression(snapshot)` support separate campaigns and preserve the original one-argument constructor. `Catalog.extend(Loot.catalog, snapshot)` returns a filtered shallow copy. Treat templates as read-only. Use `Loot.make_item` for rolls.
- `Catalog.by_id(Loot.catalog, visual_id)` returns a fresh base resource even for a locked design. A save adapter should restore the saved rarity, modifiers and affixes without rerolling. Original paths and IDs remain greatsword 0, longsword 1, daggers 2, spear 3, warhammer 4, axe 5 and shield **catalog** 6. Numeric legacy drops still resolve against that catalog. New drops carry their actual Item resource.
- Combat IDs 6–11 follow the table below. New shield sprite IDs are 2–4. The player-only art resolver leaves the monster sword in Armory.WEAPONS[6] and leaves the original shield textures at 0–1. To extend again, append the resource in catalog.gd, assign a group, and match the combat table, player sprite, angle, trail and sound indices. The template title must match Weapons.NAMES for combat equipment.
- New grips are at the horizontal center and eight pixels above the bottom. The flail head and chain pivot at the ferrule. Facing is inherited from the player. Frame 2 tracks contact through windup, attack-speed modifiers and hit stop. New shields show while carried or raised. Higher tiers add edge pigment, runes, motes and gold inlays. All effects are local to the equipment.

## Balance

Common ground-chain DPS uses the live inventory's normalized damage divided by windup plus recovery over one full chain. It excludes hit stop, rounding to physics ticks, travel, buffs and affixes. The original six range from 55.96 to 71.88. These are deterministic comparison values, not measured player performance.

| ID | Weapon | Opener windup / recovery (s) | Reach | Chain DPS | Tradeoff |
|---:|---|---|---:|---:|---|
| 6 | Rapier | .085 / .165 | 80 | 60.67 | No back hit, 40% stagger duration and 25% push |
| 7 | Scythe | .23 / .39 | 86 | 60.45 | Covers 40 px behind, slow reset |
| 8 | Halberd | .29 / .40 | 113 | 56.29 | Below 46 px forward, damage falls to 60% |
| 9 | Twin Axes | .09 / .12 | 46 | 69.07 | Four short-range hits, tighter roll window than daggers |
| 10 | Flail | .32 / .19 | 73 | 61.95 | Delayed contact, comparatively fast follow-through |
| 11 | Executioner's Blade | .41 / .56 | 78 | 65.55 | 61 and 76 damage, final 15 ms roll window |

Aerial attacks retain the existing 0.75× windup, +60 ms recovery and 1.15× rounded damage rules. Guard plus aerial attack uses the existing 96 px, 34 damage slam without the spacing penalty. No new active input is registered.

| Shield | Block | Guard mobility | Guard cooldown |
|---|---:|---:|---:|
| Buckler | 12% | 0% | .46 s |
| Original | 20% | −5% | .65 s |
| Heater | 25% | −9% | .75 s |
| Tower | 35% | −19% | .96 s |

The cooldown is the existing shared guard/roll timer following parry input. The perfect-parry window remains 130 ms. Existing rarity modifiers still apply to block and mobility.

Every biome keeps its original 10,000 tickets. Legendary occupies only tickets 9990–9999 in biome four and later. Rare begins in biome two and epic in biome three. The extra selection stream preserves the base rarity sequence and merchant offer count. Blacksmith transactions never issue loot tickets.

## Existing file changes

| File | Reason |
|---|---|
| combat/weapons.gd | Append IDs, names, steps, visual entries and roll windows |
| combat/game.gd | Accept and publish progression, initialize loot, select shield recovery and sprite |
| combat/hits.gd | Direction, rear sweep, spacing and stagger rules restricted to new attacks |
| items/loot.gd | Filter a per-instance pool while retaining the base catalog, tickets and affixes |
| inventory/run.gd | Reapply snapshot on reset and resolve shield art on equip |
| encounters/field.gd, economy/run.gd, encounters/rewards.gd | Pass progression to future merchant and chest generation |
| ui/equipment_inventory.gd | Mount the Blacksmith for campaign hosts and display shield cooldown |
| visuals/player_visual.gd, visuals/weapon_visual.gd | Time new poses and draw the selected equipment |
| ui/equipment_accents.gd | Resolve player sprites and scale details with rarity |
| ui/hud.gd | Use expanded names, fit long captions and tolerate preview scenes without a biome |
| vfx/combat.gd, audio/combat.gd | Extend trails, hit feedback and pitch tables for IDs 6–11 |

## Verification

Run from the root using Godot 4.5.1. The last command requires a graphical display and regenerates all four PNG previews.

```sh
godot --headless --import
godot --headless -s arsenal/test_arsenal.gd
godot --headless -s items/test_loot.gd
godot --headless -s items/test_affixes.gd
godot --headless -s inventory/test_inventory.gd
godot --headless -s world/test_run.gd
godot -s arsenal/preview.gd
```

The arsenal suite enumerates every rarity ticket, checks seeded rolls and merchant replays, exercises the inventory and combat scene, taps a relocated attack control, and checks a skeleton's warning zone and animated attack. The previews use fixed poses, explicit tiers and a nine-ore fixture. See the [sprite license](../assets/arsenal/LICENSE.md).
