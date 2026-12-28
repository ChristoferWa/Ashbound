# Ashbound presentation

In main.tscn keep CombatEffects and HUD as Node2D children of Ashbound in that order, with identity transforms. Both read the parent main.gd instance and request redraws on physics ticks. Neither writes game state, consumes events or advances timers. Coordinates refer to the current 640 × 360 canvas.

- HUD reads hp (0–100), room (zero based), won, cleared(), font, weapon (index into WEAPONS) and rarity (0 common, 1 rare). For drops with x, weapon and rarity it displays the last entry within 70 horizontal units of hero.x, matching perform("loot").
- buttons maps action names to centers. fingers maps touch indices to held actions. The parent owns the 26-unit hit radius, drag transitions and restart on any nonempty action. Both defense controls read cooldown in seconds. The ring uses the maximum shared lockout of 0.70 seconds, so a 0.65-second parry starts slightly filled.
- CombatEffects mirrors the hero transform using hero, facing, camera_x, elapsed, shake and dodge_time. attack_time counts down from attack_duration. Radii follow weapon order, rarity changes hue and combo 3 takes precedence. Particle dictionaries supply world position p, velocity v, remaining life and color. The parent handles simulation and hit stop.

The parent still renders the original HUD under opaque replacements and the base sword arc and particles under highlights. Keep positions synchronized if changing the parent. Once main.gd can change, remove its final HUD block starting at the health bar to avoid overdraw. Keep the base combat primitives.

## Godot 4.5.1 checks

Run from the imported project root.

```sh
godot --headless --import
godot --headless --script tests/hud_smoke.gd --quit-after 90
godot --script tests/hud_smoke.gd --quit-after 90 -- --capture
```

Check for "HUD smoke passed" and no script errors. The last command requires a display and writes combat, defeat and victory PNGs to /tmp. These synthetic states exercise the existing input handler directly. Verify physical multitouch, launcher masking and performance on Android separately.
