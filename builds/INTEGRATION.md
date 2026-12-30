# Equipment synergies

The release campaign inherits the inventory controller. No extra scene,
autoload, save migration or character selection change is needed.

## Rolls and saves

`items/loot.gd` still consumes one existing affix ticket per roll.
`builds/catalog.gd` maps that ticket to one rare effect or a compatible
epic pair. Each rare can work with a common item in the other slot.
Epic pairs supply their own trigger. Examples include Chilling with Shatter,
Frozen Guard with Winter's Grasp, and Static Charge with Stormbound.
Weapons and shields have separate pools. The merchant uses a separate
seeded stream keyed by location so the original family, style, price and
rarity rolls stay in sequence. Never roll again for a preview.

Common and uncommon stats, drop frequency and legendary pairs are unchanged.
Biome 1 caps at uncommon, biome 2 at rare and biome 3 at epic. Legendary
occupies tickets 9990–9999 of 10,000 in biome 4 and later. No luck bonus
or roll retries apply.

`Item.EFFECTS` is the description and save-validation registry. Keep its
snake_case keys stable. The existing codec persists rolled IDs, modifiers
and physical item IDs directly. Older items keep their original affixes.
Future rolls with a given seed are reproducible under the new catalog,
but the expanded pools change which affixes future tickets select.
The old executable cannot interpret new IDs. Like Riposte, temporary
buffs, charge counters and target timers reset on checkpoint restoration.

## Shared combat contract

1. In `combat/hits.gd`, call `game.build_impact(enemy, damage, slam)`
   once after reach and weapon adjustments and before `relic_impact`.
   Use its return value. This records a real contact and evaluates
   conditions on the target before the current hit applies statuses.
   A miss, status tick or parry pulse never enters this hook.
2. The inventory controller drains the contact list after direct damage.
   It calls `effects.on_hit(game, target, true, first_contact)` once per
   contact, then `relic_finish_hits()`. Only the first contact advances
   Ember Strike and Static Charge. The third connected swing consumes
   the counter even on a kill. The existing resolver owns direct drops.
   Only real arcs notify `relic_arc`, which lets Thunder Rune select one
   surviving victim. Tempest takes priority over Stormbound, then the
   ordinary lightning arc.
3. For future abilities, keep secondary damage out of both direct hooks.
   An ability explicitly classified as a weapon strike may join the same
   resolver batch. Separate multiple independent strikes into distinct
   batches. Provide target dictionaries with hp, max_hp, kind and x.
   Reserve fire, poison and bleed in `statuses` for equipment. Other keys
   are ignored by its clock. Chill, shatter_lock and shocked are separate
   per-target timers. Current player thresholds use the 100 HP ruleset.
4. Only an accepted dodge starts Momentum. Perfect parry confirmation
   triggers guard effects once. Advance timers once per unpaused
   simulation step through `tick_status_effects`. Never advance them in
   UI or rendering. `gear.stats(hp, riposte, build.speed_factor())` is a
   fresh snapshot. Weapon swaps clear buffs and counters without refunding
   cooldowns. Duplicate IDs in both slots are applied once.
5. The enemy adapter slows only APPROACH by 20% (bosses 10%). It takes
   the stronger of equipment chill and relic slow. Windups, dashes,
   warning windows, hazards and recovery retain normal timing.

## Limits and balance

| Family | Stable IDs and tuning |
|---|---|
| Fire | `scorching` adds 8% against burning foes. `ember_strike` applies four 2-damage ticks on the third swing within a rolling 4s window. `heatwave` hits one neighbor for 3 within 100 px every 1.5s. `combustion` hits two for 5 within 85 px on a burning kill every 2s. |
| Poison | `toxic_edge` applies four ticks of 2 every 0.8s. With ordinary poison, keep the larger tick count and faster rate. `corrosion` adds 7% against poisoned foes. `virulent` spreads three ticks to one unpoisoned neighbor within 100 px every 3s. `venom_harvest` heals 3 below 70 HP every 6s on poisoned kills. |
| Frost | `chilling` slows on contact for 1.5s. `shatter` consumes chill for +15% damage and prevents rechill for 2.5s. `frozen_guard` chills three foes within 100 px on perfect parry. `winters_grasp` chills two neighbors within 100 px every 3s. |
| Lightning | `conductive` adds 2 to equipment lightning against a foe shocked in the last 3s. `static_charge` deals 3 every third swing with a rolling 3s window. `stormbound` adds two arcs of 5 within 130 px every 2s. `thunder_guard` pulses for 4 against two foes within 100 px on perfect parry every 2s. |
| Physical | `executioners_edge` adds 12% against enemies at or below 30% health. `bloodsteel` adds 10% at 25 HP or less. `momentum` adds 8% attack speed for 1.5s every 3s after dodging. `counterforce` adds 5 to one melee contact within 2s of a perfect parry. Slams do not spend it. |

The five conditional percentage bonuses share a +20% additive cap per
target before Counterforce and the existing relic calculation. Riposte
and Fury retain their separate stat rules. Area effects use nearest living
targets. Secondary damage and spread ticks can kill and drop loot once,
but cannot trigger further attacks, healing, explosions or spread.
Ordinary direct hits can renew a spread status as a primary application.

## Verification

Run the following with Godot 4.5.1 from the repository root.

```sh
godot --headless --import
for suite in builds/test_*.gd items/test_*.gd relics/test_relics.gd persistence/test_save.gd; do
    timeout 45 godot --headless -s "$suite" || exit 1
done
```

The build tests use a unique temporary user directory for the disk round
trip. They verify the full rarity table, seeded item and merchant rolls,
legacy and new equipment, actual hits and movement, effect budgets and
relic interactions. Check combat pacing on a device before release.
