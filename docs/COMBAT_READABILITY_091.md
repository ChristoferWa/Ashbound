# Combat readability for 0.9.1

Branch `feature/combat-readability-091` started at origin/main `f5e53af1b54409453ce5a9742ff9c220fc3a8b74`. The release version, game rules, controllers, camera and builds are unchanged.

## Runtime evidence

| Scenario | Godot 4.5.1 capture |
| --- | --- |
| Thrust wind-up and ready skill | [Guard](combat-091/guard.png) |
| Ice spires, cooldowns and multiple hits | [16:9](combat-091/combat-1280.png) · [19.5:9](combat-091/combat-1560.png) · [20:9](combat-091/combat-1600.png) |

These are rendered campaign frames with scripted combat states, frozen simulation and real Mobile controls. The boss was placed in a starting room for repeatability. X11 and Mesa llvmpipe rendered the images. The project keeps its 640 × 360 layout with side bars on wide windows. A synthetic inset exercises safe-area consumption. Physical Android cutouts, finger ergonomics and GPU frame time still need device verification.

## Ownership and integration

- **HUD** stays at the existing HUD node path. It owns a persistent CanvasLayer at 5 and a single drawing surface. Only changes to displayed state invalidate drawing. The top strip uses 43 logical pixels and reserves 46 at the right for the gear button. Player HP uses the existing 100-point scale. The field still owns run state, site markers and drinking effects. Its former resource string and the boss portrait's screen bar shared the same vertical space. Both readouts now live in the strip. The previous hardcoded act/version label is replaced by room or boss information.
- **Agent 1** should transform the world canvas only. HUD reads Mobile.safe in viewport units. Avoid scaling the HUD layer or applying camera offsets to its surface. Enemy paint receives feet with camera_x already subtracted. Labels and impacts keep world hit coordinates and subtract camera_x once at draw time. The game node supplies vertical translation and the player marker uses player_visual.position. If manual x scrolling is retired, migrate the existing world subtraction sites together. The regression test changes canvas scale and translation independently of the HUD.
- **Agent 2** retains layer 10, input routing, gear, contextual actions, joystick, ability button and touch layout. Mobile.reflow converts the display safe rectangle to viewport coordinates and excludes the top 44 pixels from Mobile.area. Preserve this contract or update the toolbar and regression checks together. Reconcile changes to controls/test_mobile.gd if both branches touch that test. The status strip has no Control nodes that intercept input.
- **Boss state** comes from the first living classified enemy in the current array. The eight majors and four minibosses use an amber track, title, phase and numeric HP. Only majors have a midpoint tick. Death, victory, replacement and tree teardown remove the readout. The portrait retains the zones, projectiles and defeat effect. The shared wind-up meter uses state and remaining/anticipation directly. The combat adapter owns the original four directional warnings. Expansion visuals keep their existing zone geometry.
- **Damage** previously had hit flashes and sparks but no general floating damage renderer. CombatEffects samples HP by visual identity. A maximum of 16 labels rise for 0.58 seconds, with outlines, separate incoming color and a bounded placement search. They stay at the impact location as the camera moves. Same-target changes between samples appear as net HP loss, including any clamping or overkill represented by the game. Preexisting damage on first observation is excluded. Very dense groups can crowd the available space. This adds no per-hit nodes, particles or shaders.

## Baseline and fixtures

Clean main was imported with the same engine. The original smoke, combat and presentation scripts stopped on script errors and timed out. Departure passed with a fresh profile. A repeated departure on a populated profile rejected a new run, so use isolated homes.

| Original script | Baseline and change |
| --- | --- |
| tests/hud_smoke.gd | Line 12 read right after Mobile cleared the legacy button dictionary. The smoke test now mounts the original button-driven game. |
| tests/combat.gd | Line 33 expected unmodified chain damage in a generated campaign. The fixture now mounts combat/game.gd. It asserts current weapon IDs, the starter shield's 20% block with held input and the exact seeded dagger drop. Damage, chain, roll and plunge checks remain. |
| visuals/test_combat.gd | Line 37 called strike without preparing a move. The campaign now has a fixed guard target and an actual attack start before strike. |
| controls/test_mobile.gd | Lines 41–42 expected a hidden interact target and obsolete left/right entries. The test now uses main.tscn, joystick ownership, two holders on a shared action and a real item for contextual comparison. |
| Remaining original visual, enemy, boss and roster checks below | Passed on main. The new readability test additionally exercises the persistent campaign with Mobile attached. |

## Reproduction and results

Godot 4.5.1.stable.official.f62fdbde1 on Linux. Import exited 0. All 13 scripts exited 0 with no script or parse errors, including 1,128 roster checks. The capture run passed with only an unsupported V-Sync warning. Run from repository root with a fresh HOME per script.

```bash
G=/tmp/Godot_v4.5.1-stable_linux.x86_64
HOME=$(mktemp -d) "$G" --headless --import
for t in tests/hud_smoke tests/combat visuals/test_combat release/test_departure tests/readability tests/enemy_combat tests/enemy_visuals tests/player_visual bosses/expansion_090/test_encounters enemies/expansion_090/test_integration enemies/expansion_090/test_roster controls/test_mobile abilities/test_abilities; do
  log=$(mktemp)
  HOME=$(mktemp -d) timeout 60 "$G" --headless -s "$t.gd" >"$log" 2>&1
  echo "$t $?"
  grep -E 'ERROR|Parse Error|WARNING|passed|PASS|failures|Failures' "$log" | head -8
done

# Use an isolated display for the full-window capture.
Xvfb :92 -screen 0 1700x800x24 -nolisten tcp &
HOME=$(mktemp -d) DISPLAY=:92 timeout 60 "$G" --rendering-method gl_compatibility --audio-driver Dummy -s tests/readability.gd -- --capture
```

The baseline used the same headless invocation with a 10-second timeout on the four requested scripts and 45 seconds for the extra mobile, enemy and visual checks. Use an empty profile to avoid writing existing save data.

## Files

- `bosses/expansion_090/portrait.gd`
- `controls/test_mobile.gd`
- `docs/combat-091/combat-1280.png`
- `docs/combat-091/combat-1560.png`
- `docs/combat-091/combat-1600.png`
- `docs/combat-091/guard.png`
- `encounters/field.gd`
- `enemies/combat_adapter.gd`
- `enemies/expansion_090/visual.gd`
- `tests/combat.gd`
- `tests/hud_smoke.gd`
- `tests/legacy_fixture.gd`
- `tests/readability.gd`
- `ui/hud.gd`
- `vfx/combat.gd`
- `visuals/enemy_visual.gd`
- `visuals/expansion/creature.gd`
- `visuals/monster_pack.gd`
- `visuals/test_combat.gd`
- `docs/COMBAT_READABILITY_091.md`
