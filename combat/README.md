# Ashbound 0.5.0 combat

Run main.tscn. Tap HIT (J) once per swing. The last 140 ms of
recovery accept one buffered attack. Continue within 360 ms after
recovery to advance the chain. ROLL (K) cancels only late recovery.
Movement, jumping, platforms and roll speed use the original simulation.

| Weapon | Damage sequence | Opening reach (px) | Opening windup / recovery (ms) | Roll cancel (last ms) |
| --- | --- | ---: | ---: | ---: |
| Greatsword | 30 → 42 | 85 | 200 / 290 | 60 |
| Longsword | 20 → 18 → 30 | 63 | 120 / 190 | 120 |
| Daggers | 11 → 11 → 12 → 19 | 43 | 60 / 120 | 110 |
| Spear | 19 → 17 → 29 | 105 | 140 / 230 | 100 |
| Warhammer | 45 → 62 | 74 | 300 / 420 | 30 |
| Axe | 26 → 35 → 31 | 57 | 170 / 250 | 80 |

Jump and attack for a faster aerial opener with extra recovery. Hold PARRY
and tap HIT in the air (or S + J) for a plunge. Landing on the floor
hits both sides within 96 px for 34 base damage. Ledges stop the plunge
without hitting enemies below. Landing recovery lasts 380 ms.

Tap PARRY (L) for a 130 ms perfect parry, including after a quick release.
Success negates one hit and grants 350 ms immunity. Keep holding to take
30% damage rounded up afterward. Blocking covers melee and arrows from
either side because hurt_player receives only a damage amount. Raising
the shield shares a 650 ms cooldown with rolls. Attacking lowers it.

## Integration

- main.tscn binds game.gd, a main.gd subclass. Existing touch indices,
  drag transitions and keyboard events feed perform(action). The subclass
  tracks shield release. Call perform("parry") to raise it and set guarding
  false to lower it from a custom controller.
- _simulate(delta) owns pending_hit and disables the inherited fixed hit
  trigger while calling the parent once per tick. The parent still owns
  attack_time, collision, enemy updates, hit stop and room transitions.
  load_room clears action state. reset_game also resets equipment.
- weapons.gd defines zero-based IDs and per-step stats. combo is one-based.
  hits.gd resolves one impact against the room's enemy dictionaries.
  Rare gear adds four damage. Drops store the full ID in weapon.
- equipped is the gameplay ID. The inherited weapon field indexes three
  existing sprite and VFX sets. Spear and warhammer reuse greatsword art,
  axe reuses longsword. labels.gd adapts HUD text for full IDs. Update its
  two text anchors if the equipped slot or result layout moves.

## Headless checks

From the repository root with Godot 4.5.1, import once and run each suite.

```sh
godot --headless --import
for test in tests/*.gd; do
    timeout 30 godot --headless --script "$test" || exit 1
done
```
