# ASHBOUND 0.9.1 mobile controls

At 640 × 360 the default joystick moves from about (85, 299) to (48, 312). Its visible diameter drops 12.5% to 84 units. The hit diameter stays at 96. The outline uses half the configured opacity at rest and full configured opacity during contact. A translucent fill keeps the hero visible. The editor shows the full target.

Attack and parry sit above dodge and jump. The attack target grows to 58 units and the others remain 52. The four default opacities are 68%. The flask, ability and contextual interaction retain their registered positions.

[Idle](mobile-idle.png) · [Moving right](mobile-active.png)

These are 1280 × 720 Godot campaign captures using Linux OpenGL compatibility rendering and a simulated touch. The existing HUD version text is unchanged. The pad can still overlap the player at the left edge.

## Integration contract

- Mobile stays on its own CanvasLayer. World camera changes should affect only the world canvas. The viewport screen transform maps the display safe rectangle into logical coordinates. Reflow reserves the editor strip and cancels existing touches.
- Layout.circle returns the interaction radius. Only drawing shrinks the joystick. Existing normalized centers, diameters, opacity and automatic collection in user://touch_controls_v2.cfg take precedence, including previously saved defaults. Missing entries and Reset use new defaults. No campaign migration.
- The first stick contact owns movement until release or cancellation. The horizontal threshold remains 0.18 and down remains 0.55 of the touch radius. Other fingers can slide between actions. The shared game.fingers dictionary, joystick_down, perform calls, registered signals and keyboard bindings remain in place. Focus loss and suspension release all contacts. Stale drags cannot start actions.
- No changes required in camera, combat, persistence or Android packaging. docs/.gdignore excludes captures from Godot import.

## Verification

Godot 4.5.1 stable f62fdbde1. Before editing, on f5e53af, the mobile test reported “default hit interact” and stopped at line 42 reading the removed left key. The updated test exercises the current campaign, contextual item comparison and real touch events. The traversal fixture also checks down plus jump.

Run from the repository root in Bash. Use a fresh home for each suite run. Reusing the departure checkpoint produced “Gatekeeper departure failed” on a second run.

```bash
G=/tmp/Godot_v4.5.1-stable_linux.x86_64
export HOME=/tmp/ash
"$G" --headless --import
export HOME=$(mktemp -d)
for t in controls/test_mobile traversal/test_traversal hub/test_refuge abilities/test_abilities release/test_departure; do
  timeout 45 "$G" --headless -s "$t.gd" || exit 1
done
```

Import and all five scripts exited 0 with no script or parse errors. Mobile also checks cancellation, simultaneous actions, reused fingers, interruption, settings, hit separation, 2× world zoom and simulated 1920 × 1080, 2340 × 1080 and 2400 × 1080 displays with asymmetric insets. The latter two use the project's fixed aspect and centered side margins.

The editor reported missing Android build-tools. No APK or physical device test was performed. Device-specific gesture interception, thumb comfort and real suspension behavior still need Android validation.
