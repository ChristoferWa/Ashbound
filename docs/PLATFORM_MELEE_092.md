# Platform melee 0.9.2

Enemies of biomes 5–8 that followed the hero onto a platform could not be hit
by melee. They could also be hit through the platform from the floor below. Melee
now uses the height at which the enemy is drawn.

| `main` at 9bd8e7c: 80 → 80 HP | Fixed: 80 → 51 HP |
|---|---|
| ![](platform_melee_092/before.png) | ![](platform_melee_092/after.png) |

Same room (`frozen_ascent`), positions and swing, captured 14 frames after the attack button.

## Cause

Two 0.9.0 branches stored enemy height differently:

- Species 13–28 write `enemy.y`. Their sprite is drawn there and `lift` is derived from it.
- `traversal/room.gd` writes `floor_y` for every enemy. It applies falling but never
  jumping, so for species 13–28 it stays at 300 when they climb.

Commit 33892fd merged the branches and made `combat/hits.gd` read `floor_y` first. From a
platform at y 229 the resolver saw a target 71 px lower, outside its 58 px limit.

The existing tests passed because they called the resolver without running traversal, so
`floor_y` did not exist and `y` was used.

## Which position each system uses

All are world coordinates.

| System | Position | Correct before? |
|---|---|---|
| Drawing, species 13–28 | `enemy.y` | Yes |
| Drawing, species 4–12 | `floor_y - lift` | Yes |
| Drawing, species 0–3 and bosses 40–47 | `floor_y`, normally the ground | Yes |
| Player melee | `floor_y`, then `y` | **No** |
| Abilities | `floor_y - lift` | Yes, except species 13–28 spawned on a ledge, where the height was subtracted twice |
| Enemy attacks and bolts, 13–28 | `enemy.y` at windup | Yes |
| Enemy attacks and arrows, 0–12 | `floor_y` | Yes |
| Boss attacks and shots, 40–47 | `GROUND` | Yes, bosses do not climb |
| Movement and lift, 13–28 | `enemy.y` | Yes |
| Traversal | `floor_y` | Yes for 0–12. For 13–28 only the floor below |
| Camera | Reads `hero`, changes only drawing | Not involved |

## Fix

- `enemies/expansion_090/kinds.gd`: new `feet(enemy, ground)`, the only definition of drawn feet.
- `combat/hits.gd`: uses it for contact height, wall checks, knockback and the hit burst.
- `abilities/controller.gd`: uses it instead of its own formula.
- `traversal/INTEGRATION.md`: corrected the advice to read `floor_y` for feet.

Reach, vertical limits (35 px up, 58 down, 78 in the air, 12 for slams), damage, HP, timing,
AI, traversal and camera code are unchanged.

## Behaviour to know about

- **Species 13–28 in mid-leap** can no longer be hit from the floor when they are more than
  35 px above the hero. 0.9.1 allowed it because it ignored their height. This mostly
  affects the Cathedral Gargoyle's plunge, which rises 65 px.
- **Species 4–12** hop up to 54 px in place. They remain hittable from their floor at every
  moment, as before, and are now also hittable from a ledge at the height they are drawn.
  Using only the drawn height would have removed most of the window for hitting a Coalwing or
  Briar Stag during its leap.

## Reproduce

1. Check out `main` at 9bd8e7c and start `enemies/expansion_090/arena.tscn`, or any combat
   room with platforms in biomes 5–8.
2. Stand on a platform at least 59 px above the floor (y 241 or less).
3. Let a melee enemy such as a Frost Knight jump up to you, then attack it. No damage.
4. Drop to the floor and attack while it is above you. It takes damage through the platform.

## Tests

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --import
godot --headless --path . -s tests/platform_melee.gd
```

| | Failures of 4591 checks |
|---|---|
| `main` at 9bd8e7c | 1013 |
| With the fix | 0 |

| Section | Covers |
|---|---|
| `follows_player` | All 16 species on the hero's platform, from below, far above, behind and at exact reach |
| `real_attack` | The attack button through windup to damage |
| `jump_and_fall` | Every frame of a climb and a drop, grounded and aerial |
| `lift` | Coalwing and Briar Stag leaps, from the floor and from a ledge |
| `ground` | Species 0–28, minibosses and bosses 40–47, elites on platforms |
| `abilities` | Target height, area and travelling abilities on two floors |
| `enemy_attacks` | Strike zone height and bolt origin |
| `camera` | Four zoom levels and three positions give identical hits |
| `rooms` | Every ledge in every room of all eight biomes, against every other height in the room |

Godot 4.5.1 on Linux, one isolated profile per suite: import, a 120-frame start and all 43
existing suites pass before and after, including combat, enemy, ability, traversal, camera
(with rendered alignment), expansion and release departure. No SCRIPT ERROR or Parse Error.

Not tested: an Android device, or an APK export.

## Integration risks

- `tests/platform_melee.gd` is not in the Android workflow, because shared CI was out of
  scope. Add it to the "Validate world expansion" list when integrating.
- Other 0.9.2 branches that touch `combat/hits.gd` or `abilities/controller.gd` can conflict.
  Keep `EnemyKinds.feet`. Do not read `floor_y` first again.
- `y` marks an enemy that controls its own height. A new species with a `y` that is not its
  feet would be hit at the wrong height.

Found and left alone:

- Lightning arcs, Wildfire and similar item effects pick nearby enemies by x only, so they
  still reach other floors.
- Loot from species 13–28 appears on the floor below the enemy, not on its platform.
- Species 13–28 are not carried by moving or floating platforms (from reading the code, not tested).
