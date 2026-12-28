# Ashbound 0.6.0 equipment

Run `godot res://inventory/run.tscn` with Godot 4.5.1. This inherited scene adds the equipment integration without changing the existing launcher, world, touch layout or main scene. The project default still starts 0.5.0.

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

## Builds

Rare weapons roll one attack effect. Rare shields roll one utility effect.
Epic equipment rolls one from each group. Duplicate effects across both
slots apply once. The item style and rarity generator retains its original
seed sequence. A separate seeded stream selects affixes. Cosmetic motes
use animation time and never call a random generator.

| Attack effect | Rule |
|---|---|
| Fire | 2 damage every 0.5 seconds for 3 ticks |
| Poison | 2 damage every second for 5 ticks |
| Bleed | 3 damage per hit after one second, capped at three stacks per burst |
| Chain lightning | 4 damage to one other living foe within 130 px, once per second |

Refreshes preserve the next tick. Effects cannot trigger additional attacks.
Fire rewards short fights, poison rewards disengagement and bleed favors
fast chains. Enemies retain applied statuses after a gear swap.

| Utility effect | Rule |
|---|---|
| Riposte | Perfect parry grants 20% damage for 2 seconds |
| Fury | 15% faster attacks at 35 HP or less |
| Harvest | Kills below 50 HP restore 4 HP |

Heavy legendary weapons spread fire from burning kills within 130 px.
Swift legendary weapons turn a perfect parry into an empowered lightning
strike on the next hit, dealing 8 to every other foe in range. Legendary
shields pair Riposte with Sanctuary, healing 2 per second for 3 seconds
after a perfect parry. Parrying refreshes these bonuses. Swaps clear
temporary bonuses and preserve the lightning cooldown.

## Integration

- Open Settings → Inventory. W and S mark equipped slots. Tap a carried
  item to inspect signed differences, then Equip or confirm Discard.
  The loot comparison offers Store in pack, Equip or Keep current.
  Full packs leave drops on the floor. Swaps remain available within the
  pack. Finish an attack before equipping.
- Instantiate `res://inventory/run.tscn` or use its root adapter on the
  existing scene hierarchy. It mounts UI under Mobile and accents under
  the two weapon poses, inheriting their grip, rotation and facing.
  It uses Mobile's Menu, Comparison, Gear and safe rectangle. It never
  writes control bindings. The original picker remains available for
  standalone offer screens.
- Call `start_run(seed)` for deterministic runs. Set `game.biome` from
  one-based progression before `spawn_drop(x)`. The current world supplies
  no biome transitions, so the adapter defaults to 1. Rooms do not
  unlock tiers. Only spawning rolls loot. Menu actions retain the exact
  Resource instance. Use `Loot.make_item` only for tests or previews.
- `inventory/pack.gd` extends Equipment. Use `collect(item)`, `carried()`
  (a snapshot), `current(slot)`, `compare(item)`, `equip_carried(item)`
  and `discard(item)`. The 12 carried slots exclude equipped items.
  Identity distinguishes identical rolls. A swap updates both owners
  before emitting `changed(slot, item)`. Reserve direct `equip` for setup.
- `gear.stats(hp, riposte_seconds)` computes a fresh snapshot from base
  values and modifiers. Cards show opener values before conditional
  bonuses. Active build includes them. Opener damage rounds at impact
  preparation. Later swings retain the original timing and damage ratios
  and reach offsets. Shield mobility adjusts guarded travel.
- One `items/effects.gd` instance per run receives `on_hit(game, target,
  direct_drop_handled=false)` after direct damage, `on_parry(game)` on a
  successful perfect parry, and `tick_status_effects(game, delta)` in
  unpaused simulation seconds. `on_kill(game, enemy, drop_handled=false)`
  is idempotent and handles rewards for direct and secondary kills.
  The host provides gear, hp (max 100), enemies with hp and x fields,
  and spawn_drop(x). Status clocks and reward markers live on the enemy.
  The 0.5 resolver already drops direct kills and has no hit signal.
  The adapter compares HP around potential impacts and passes true for
  those drops. Replace that sampling with a single direct on_hit call if
  the combat module publishes an impact event.

## Validation

From the repository root with Godot 4.5.1, run

```sh
godot --headless --import
for test in items/test_*.gd inventory/test_*.gd; do
    timeout 30 godot --headless --script "$test" || exit 1
done
godot --headless res://inventory/run.tscn --quit-after 10
```
