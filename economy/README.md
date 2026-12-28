# Run economy and survival · 0.6.0

Launch `godot encounters/run_demo.tscn` to play the opt-in scene. It inherits the current game and uses its mobile controls, combat, gear and loot. The project still launches the original scene by default.

![Shop at the mobile reference size](market.png)

## Play

- Walk within 48 world pixels to collect gold and ore with automatic collection enabled. With it disabled, tap **USE** to gather nearby drops. Gear always requires USE and goes to the bag. The existing LOOT action still handles regular combat equipment.
- In rooms one and two, try the first ledge chest, defeat enemies 1 and 2 (zero-based), and climb to the right ledge for the guarded chest. Tap USE to open, then USE again to gather any remaining drops. Gold is yellow, ore teal and gear violet.
- Tap USE at the merchant near the exit. Select a row to compare it with the current slot, then tap Buy. Leave the counter and tap USE away from pickups or sites to compare bag items. Keep cycles to the next item on the next press. Take explicitly equips through the game's equip_drop path. Purchases never equip gear.
- Tap **HEAL** while injured and out of an attack, guard, roll or hit stop. The bottle lifts over 0.65 s. Damage or a conflicting action cancels with a 0.75 s retry delay. Completion spends one of two charges, restores 30% of maximum HP rounded to the nearest point, caps at maximum, and starts a four-second cooldown. Room two has one rest point near the entrance. Each point or merchant can restore one charge once. A full flask consumes neither the opportunity nor gold.

## Integration

Use encounters/run_demo.gd as a working host example. Its fixed seed and exported normalized centers are for repeatable testing. For generated runs, supply the run's actual seed, stable IDs and layout defaults.

1. Add one encounters/field.gd Node2D under the game, then call `field.bind(self, $Mobile, heal_center, use_center)` once. It registers movable `heal` and `interact` actions through mobile.register_action. To wire a custom host directly, register `mobile.register_action("heal", "HEAL", center)` and route the action to `field.action("heal")` instead of double-binding. The field uses Mobile.nearby and collect_requested, so settings remain owned by Mobile. Keep it on the default pausable process mode.
2. On reset call `field.start(run_seed)`. This replaces the wallet, materials, bag, ward, flask, drops, claims and stock. Set `field.maximum` and `field.run.transition_amount` (default 5, use 0 to disable). At transition replace the existing +25 with `hp = field.run.transition_hp(hp, field.maximum)` exactly once. The demo compensates using pre-transition HP because the existing game already applied +25. Do not retain both approaches.
3. After room load call `field.enter(room_id, one_based_biome, sites)`. Each site supplies a room-unique string id, kind (chest, merchant or rest), world-space feet point and optional chest guards array of enemy string IDs. Call `field.slain(enemy_id, feet, elite)` on death. Keep spawn IDs stable across revisits and choose genuine designated sites. Duplicate deaths and openings are ignored. The demo uses static spawn indices and room + 1 as a biome stand-in.
4. For a confirmed incoming hit after invulnerability and parry checks, cancel the flask and pass damage through `field.run.absorb(amount)` once. The single-use ward absorbs up to 12 before shield mitigation. Skip damage if zero. The field also detects HP loss during a drink. Advance the flask only once per simulation tick, which the field already does.
5. The market owns pause only when it opened during play. Its five rows are snapshots. Use `run.buy(shop_id, index)` for the synchronous transaction. No client-supplied price, item or count is accepted. Open the same source ID to retain sold rows. The bag, wallet and ore are run-local. Ore is available to future material sinks.

## Balance and verification

Biome b is clamped to 1–4. A kill yields 3–6 + 2b gold (elite ×3), with a 33% ore chance. Ordinary chests give 11–16 + 4b gold, one ore and a 30% gear chance. Guarded chests double gold and guarantee three ore and one gear roll. Clearing the first room with both chests averages 72 gold. A common first-biome axe costs 56, a shield 39, a refill 18 and a ward 13. Higher biomes increase prices and each rarity step adds 40% of base price. The two distinct weapon rows and one shield use Loot.catalog, tier_for and make_item. Chest equipment uses Loot.roll. Seed streams are isolated by source.

Run with Godot 4.5.1 from the repository root.

```sh
godot --headless --import
godot --headless -s economy/test_run.gd
godot --headless -s items/test_loot.gd
godot --headless -s tests/enemy_combat.gd
godot --headless --quit-after 120 encounters/run_demo.tscn
```

With a graphical display, append `-- --capture` to the economy script command without `--headless` to write /tmp/market.png. The fixture supplies 300 gold for UI checks. Actual runs start at zero.
