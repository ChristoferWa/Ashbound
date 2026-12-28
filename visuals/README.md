# Enemy rendering

The root of `main.tscn` runs `game.gd`, a subclass of `main.gd`. Each room creates one renderer per spawn in array order. The current game keeps dead entries until room reset. Rebuild the renderer list if that convention changes.

- Construct `EnemyVisual.new(kind)` for types 0–2 or `BossVisual.new()` for type 3.
- Call `advance(enemy, delta)` after simulation, skipping hit stop for living actors. Death continues for five frames at 12 fps.
- Call `paint(canvas, enemy, feet)` inside drawing with screen coordinates (world x minus camera x, ground y). It restores the identity transform. Both methods treat dictionaries as read-only.
- Inputs are dir, hp, max_hp, hurt and timer. Zero timer advances gait. Positive timer fills the amber warning over the existing windup. Negative timer shows follow-through and recovery. Keep WINDUP and the recovery and hurt durations aligned with gameplay if timing changes.

## Integration constraint

The base draw routine combines bodies and UI. During synchronous parent drawing the adapter temporarily binds an empty enemy list to skip the body loop. The exit check calls cleared() before touch controls, where the adapter restores the original array, paints sprites and delegates the actual check. Outside drawing cleared() simply delegates. Keep this call after the enemy loop and before controls. A dedicated draw hook in the base script could eventually replace this dependency.

## CC0 GothicVania Cemetery fallbacks

| Kind | Character | Art |
| --- | --- | --- |
| 0 | Hollow Guard | Clothed skeleton with sword |
| 1 | Ash Archer | Bare skeleton with drawn bow and animated string |
| 2 | Ash Stalker | Hell-gato, aligned by front legs |
| 3 | The Executioner | Enlarged gold-tinted clothed skeleton with swinging double axe |

The pack lacks matching weapons, boss and dedicated attack and hurt clips. Small drawn weapon overlays, anticipation, lunge, flash and recoil supply those cues. All deaths use enemy-death. The game still owns projectile creation, damage and removal.

Run `godot --headless --import` then `godot --headless -s tests/enemy_visuals.gd` with Godot 4.5.1.
