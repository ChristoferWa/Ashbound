# World & Exploration encounters

## Play and verify

Use Godot 4.5.1 from the repository root. Press 1 through 8 in the practice scene to select or restart the corresponding encounter. The scene uses the inventory combat host without a save service, a campaign or a drop sink. It uses tinted legacy scenery until the new biome art is integrated.

```sh
godot --headless --import
godot bosses/expansion_090/arena.tscn
godot --headless -s bosses/expansion_090/test_encounters.gd
```

| Act | Biome | Boss | Challenge |
| --- | --- | --- | --- |
| 1 | 5 frozen_bastion | 1 · 40 Frostbound King | 5 · 44 Ice Warden |
| 2 | 6 ember_depths | 2 · 41 Molten Colossus | 6 · 45 Cinder Beast |
| 3 | 7 forsaken_cathedral | 3 · 42 Fallen Archbishop | 7 · 46 Cathedral Guardian |
| 4 | 8 hollow_realm | 4 · 43 Hollow Sovereign | 8 · 47 Rift Devourer |

## Room ownership

World generation selects the route and template. Its 0.9 descriptors have biome_id, progression_depth, encounter_type and enemies. The campaign calls registry.gd room_kind on the room copy before ordinary dispatch. It consumes boss and challenge templates in biomes 5–8 or an explicit numeric kind in slot zero. Reserve the entire encounter for one boss. Use its first floor socket, preferably x 360–850 with at least 200 px of player separation. Keep the 1120 px continuous floor at y 300, x 20–1100 walkable, two jumps available, and at least 120 px of overhead clearance. One-way ledges are fine. Keep traversal traps outside this encounter. The boss owns its transient attack marks. Leave y 35–64 free for the bar at 640×360.

Direct callers may use Registry.spawn(game, x, kind, progression_depth). This appends one enemy and its paired visual. Do not spawn a second copy after load_room. AI rotations and targets use no random stream. The phase break at half health clears pending damage. Floor marks lock at windup start. Cross behind a weapon, jump a sweep, leave the central mark or roll through a shot. The Colossus takes 25% extra direct weapon damage during recovery. Deal 22 damage during Ritual to break it. At most two successful rituals can create guards. Their indices stay stable and they cannot yield drops, room rewards or bestiary kills.

## Shared combat contract

classification.gd exposes is_boss for combat, is_major for major kill counts and is_miniboss for optional elites. ALL agrees with the ordinary-enemy branch's EnemyKinds.BOSS_KINDS. When combining branches, alias that constant to classification.gd ALL and keep ordinary species 13–28 in their indexed list. Resolve 40–47 through IDS before any array lookup. Preserve both loaders, with boss dispatch first. No ranges above 12 imply a particular enemy family.

Abilities use brain.lift, the existing boss damage multiplier, reduced frost duration and shield bash immunity. The adapter limits combined slow to 20%. Hurt flashes do not stop the clock. Weapon contacts enter build_impact then relic_impact. Affixes should use the existing effects.on_hit and terminal _secondary paths. Never forward a secondary hit into direct-hit callbacks. Route incoming damage through hurt_player for guard, dodge, invulnerability, flask interruption and parry.

## Persistence and merge notes

Retain the world agent's reward_depth() implementation when combining branches. It returns progression_depth in 1–4. The fallback here uses the encounter depth or the legacy biome. Do not use the graph column or biome 5–8 for loot. Use the existing loot roll with no extra legendary roll. The major kill and biome clear use the standard act receipts so run completion still works. Miniboss shards use a run-scoped miniboss/room_id receipt. Gold and materials use the economy's existing room and slot-zero claim. The persistent campaign owns payment. Do not call reward from visual, training or AI callbacks.

No checkpoint fields are required. Entry restarts the deterministic rotation. Cleared restoration sets hp and dead flags and restores the saved economy, drops and claims. Re-entry checks the slain receipt before spawning. The 0.8 generator still selects its original rooms. The new paths become reachable in a normal run with the world-generation branch.

The local pixel sprites are covered by LICENSE.txt. Existing guards and practice scenery retain the asset licenses in assets/third_party.
