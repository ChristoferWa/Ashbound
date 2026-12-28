# Ashbound 0.4.0 player visuals

Run from the project root with Godot 4.5.1. The second command opens the pose gallery. Add --headless for automated checks.

```sh
godot --headless --editor --import
godot --script tests/player_visual.gd
```

## Integration

The current main.gd draws the player, weapons, world and UI in one CanvasItem. The component stays detached until that drawing code can be changed. Adding it alone would show both heroes.

1. Instance res://visuals/player_visual.tscn once under Ashbound as PlayerVisual.
2. Call `$PlayerVisual.sync_from_game(self)` after reset and after simulation updates, including lethal damage and room changes. A parent _process callback also works. The adapter handles camera offset, shake and facing.
3. Retire the procedural body and weapon commands between the hero transform and the transform reset. Preserve the parry arc and reset. Child nodes draw above parent commands, so move foreground enemies, HUD and overlays to higher layers if they must occlude the sprite.

For independent use call `present(feet, facing, state, progress, weapon)` after ready. Feet are local screen pixels, facing is ±1, state is a clip name, and progress is elapsed fraction from 0 to 1 for attack and dodge. Weapon IDs follow WEAPONS (0 greatsword, 1 longsword, 2 daggers). The component owns no physics, input, damage or hit timing.

## CC0 GothicVania Cemetery hero clips

The 100×59 PNGs use a bottom-center pivot and nearest filtering. The adapter checks these states in order.

| State | Art and timing |
| --- | --- |
| death | No death strip. Hold hurt rotated 90 degrees on the ground. |
| dodge | No roll strip. Rotate crouch once over the 0.20 s dodge. |
| hurt | Hold the single hurt pose for the first 0.15 s of damage immunity. Parry and dodge immunity are shorter than the 0.50 s threshold. |
| attack | Sample attack 1–5 using attack_time and attack_duration. Frame 3 begins at 40% when strike becomes due. |
| jump | Jump 1–2 on ascent, then hold. |
| fall | No dedicated fall strip. Use jump 3–4 at apex and on descent, then hold. |
| run | Loop run 1–6 at 12 fps above 5 px/s. |
| idle | Loop idle 1–4 at 6 fps. |

Every pose includes a painted blade. WeaponVisual draws the existing weapon-specific swing arcs at the original radii (72/52/34 px). The painted blade remains common across equipment. Independent blade silhouettes need bladeless art and per-frame grip positions. The arc radii are cosmetic and never determine reach.
