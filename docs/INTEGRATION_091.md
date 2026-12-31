# ASHBOUND 0.9.1 Android integration

[Integration PR #34](https://github.com/ChristoferWa/Ashbound/pull/34) contains all three features. Main is unchanged. Save Integrity #31 remains separate.

## Revision and build

- Base f5e53af1b54409453ce5a9742ff9c220fc3a8b74
- #32 a0b3b2353fc531ff576feb3d0b42c1ac4ab41edb merged first as 8156efca945b445cf422302d991bd3698a8471f4. Mobile, traversal and departure passed.
- #33 fefc05fff1ac9311a0e2cb3e2671b89c2c9c5f33 merged second as f11157bffc3bc050927f97849e1e0c11d0dd9d5b. The sole conflict in controls/test_mobile.gd combined the persistent campaign, stick capture, shared attack and bash contacts, cancellation, preference reload and contextual item comparison. Mobile, readability, HUD smoke, both combat checks and departure passed after fixing a misplaced assertion.
- Interim controls and HUD revision 8d1b067653e113edb51816980e210c260fdc2c64.
- [Camera #35](https://github.com/ChristoferWa/Ashbound/pull/35) a3d900de7ec7391772f663f1b7f4d318b7fa2969 imported intact from the verified bundle against f5e53af. The feature alone passed 1,772 tracking checks, 27 rendered checks and departure. Merged last into the existing branch at 6821b409eaacf3e417e7cb1756a5ed9ad9560083.
- Camera merge conflicts in bosses/expansion_090/portrait.gd and encounters/field.gd were resolved by leaving the boss and resource readouts in ui/hud.gd. The HUD redraws its CanvasLayer surface. The portrait keeps world warnings and a screen-space defeat caption. enemies/combat_adapter.gd keeps warning outlines and clamps to the actual view width.
- [Run 52967972600](https://github.com/ChristoferWa/Ashbound/actions/runs/52967972600) completed successfully on 6821b409eaacf3e417e7cb1756a5ed9ad9560083. [Ashbound-Android 18329619348](https://github.com/ChristoferWa/Ashbound/actions/runs/52967972600/artifacts/18329619348) was unexpired and matched the merge SHA. Manifest 0.9.1, code 13, SDK 35.
- The follow-up revision tightens the traversal reset assertion and documents verification. See [PR #34](https://github.com/ChristoferWa/Ashbound/pull/34) for the exact artifact of the report-bearing commit.

## Test results

Godot 4.5.1.stable.official.f62fdbde1. Main passed 32 of 39 headless scripts. The interim build passed 40 of 40. The full integration passed 42 of 42, including 1,904 camera checks and 7,200 hazard samples. A separate rendered test passed 29 pixel checks. No SCRIPT ERROR or Parse Error appeared in the integrated import or suite logs. Some fixtures report resource leaks at exit. The local editor logged sandbox socket and SDK warnings. Android export runs on GitHub.

| Main failure | Resolution |
|---|---|
| controls/test_mobile.gd | Removed button dictionary assumptions. Verify contextual visibility and joystick events. |
| tests/hud_smoke.gd | Exercise the original button host. Readability separately mounts the persistent game. |
| tests/combat.gd | Isolate base combat from campaign modifiers. Check weapon IDs, held shield reduction and seeded dagger loot. |
| visuals/test_combat.gd | Spawn a guard and begin a real attack before striking. |
| environment/check.gd | Mount main.gd for its original three-room renderer. The campaign uses a different renderer covered by visuals/biomes/test.gd. |
| economy/test_run.gd | Remove the identical inherited EnemyKinds declaration from the demo. This was the sole exit 1. The other six timed out following script errors. |
| persistence/test_save.gd | Capture adds living species with zero kills. Compare the entire expected dictionary including sightings and require one kill for each of the 13 original species and four boss kills. No save implementation edits. |

Departure passed on both revisions with fresh profiles. It starts at the Gatekeeper, clears by setting enemy HP to zero, spawns loot, collects material, checks checkpoint generations, travels, returns and resumes with material retained and the tree unpaused. Combat and equipment tests cover attacks and collection separately. World tests passed 128 legacy seeds and 1,000 expanded seeds across 104 layouts and 16 paths. Training, refuge, vertical drop-through, all eight biomes, bosses, abilities, gear, progression and checkpoint suites passed.

Camera tests now check the actual HUD surface as well as the root, and require 44 pixels of head clearance on ledges. The old boss bar coordinates were replaced by the rendered numeric HP and half-health track bounds. Damage label pixels are checked at ground and elevated camera poses. The refuge right boundary now uses room width minus visible width. Traversal checks the exact new resting position and its scaled translation after a vertical transition.

## Camera and gameplay

The rig owns tracking, zoom, bounds and coordinate conversion. World drawing subtracts camera_x once. Root scale and vertical translation apply once. Damage numbers retain world anchors and use world_to_screen for the upper-edge decision. The inverse screen_to_world is for world picking. Touch events already use viewport coordinates. Mobile on layer 10 converts physical insets through the inverse viewport screen transform and reserves 44 pixels. HUD layer 5 uses 43 pixels and leaves 46 for the gear. Boss information has a dedicated track. Warning progress reads the existing combat state.

At zoom 11/12 the visible area grows by 19%. The floor moves from y 300 to about 245. The visible joystick diameter is 84 with a 96-unit hit target. Training uses its original single screen. Existing saved layouts take precedence.

A wider activation window can start timers earlier. The rig now computes the unrounded 0.9.0 activation origin separately from rendering during traversal, including grace. A visible edge trap may wait for its original activation threshold. All ten hazard kinds in biomes 5–8 matched the original phase and elapsed time on every frame of a 720-frame path with insets, reversal, climb and plunge. This trace samples a fixed route. It does not cover every generated encounter. No changes to damage, cooldowns, combat balance, loot, progression, generators or save format.

## Runtime evidence

[24 Godot runtime screenshots](qa091/) at 1280×720, 1560×720 and 1600×720 from [the Linux Mesa capture fixture](capture091.gd). Each row below links to the three widths. The fixture stages combat, a boss windup, loot and the traversal demo. The wider windows retain 140 or 160 black pixels per side. In the reviewed frames the player clears the joystick at the Frozen Bastion entrance, the toolbar and gear remain separate and the boss track stays above the fight. Physical thumb coverage and custom layouts can differ.

- Citadel · [1280](qa091/citadel-1280.png) · [1560](qa091/citadel-1560.png) · [1600](qa091/citadel-1600.png)
- Frozen · [1280](qa091/frozen-1280.png) · [1560](qa091/frozen-1560.png) · [1600](qa091/frozen-1600.png)
- Vertical · [1280](qa091/vertical-1280.png) · [1560](qa091/vertical-1560.png) · [1600](qa091/vertical-1600.png)
- Boss · [1280](qa091/boss-1280.png) · [1560](qa091/boss-1560.png) · [1600](qa091/boss-1600.png)
- Combat · [1280](qa091/combat-1280.png) · [1560](qa091/combat-1560.png) · [1600](qa091/combat-1600.png)
- Loot · [1280](qa091/loot-1280.png) · [1560](qa091/loot-1560.png) · [1600](qa091/loot-1600.png)
- Sanctuary · [1280](qa091/sanctuary-1280.png) · [1560](qa091/sanctuary-1560.png) · [1600](qa091/sanctuary-1600.png)
- Training · [1280](qa091/training-1280.png) · [1560](qa091/training-1560.png) · [1600](qa091/training-1600.png)

## Signing and device checks

apksigner verified the debug APKs. SHA-256 certificates differ across builds, so these packages cannot update one another in place.

- 52951882691 — b9806c48d57d1b4e898073ee9cf5530bf27de331339e96d2f4b0daf3c01ecb94
- 52952333143 — ebf707bfeeec3ca4c549c608635094cbd2c1342b40eb3aeb7ff9ee3ff9995941
- 52967972600 — ae30007124d6cd4ddb1a2e7cf2bf9168e65dc83691afe4a58b65bc17cb75c1ec

The two earlier 0.9.0 artifact downloads returned HTTP 403. Their signer is unknown. Hosted runners generate a debug keystore when absent. Signing configuration was preserved. Uninstalling risks save loss. Use a separate test device.

On Android check cutouts on both landscape orientations, thumb reach, simultaneous movement and attack, drop-through, cancellation during suspension, saved layouts after restart, boss warnings, dense labels, vertical tracking, and checkpoint resume after process death. No physical device test was performed.

## Reproduction

Run from each revision in a separate clean checkout with Godot 4.5.1 on PATH. The final inventory includes three additional headless tests.

```bash
git diff --name-only f5e53af1b54409453ce5a9742ff9c220fc3a8b74 HEAD
export XDG_CONFIG_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d)
XDG_DATA_HOME=$(mktemp -d) godot --headless --editor --import --quit >import.log 2>&1
git ls-files '*.gd' | grep -E '(^tests/|/test[^/]*\.gd$|abilities/smoke|environment/check)' | grep -Ev "legacy_fixture|camera/(capture|alignment)" |
while read -r s; do
  log=$(mktemp)
  XDG_DATA_HOME=$(mktemp -d) timeout 150 godot --headless -s "$s" >"$log" 2>&1
  echo "$? $s $log"
  grep -E 'SCRIPT ERROR|Parse Error' "$log"
done
grep -E 'SCRIPT ERROR|Parse Error' import.log
mkdir -p docs/qa091
Xvfb :92 -screen 0 1700x800x24 -nolisten tcp &
DISPLAY=:92 XDG_DATA_HOME=$(mktemp -d) godot --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 -s tests/camera/alignment.gd
DISPLAY=:92 XDG_DATA_HOME=$(mktemp -d) godot --rendering-method gl_compatibility --audio-driver Dummy -s docs/capture091.gd
gh workflow run android.yml --ref integration/mobile-091
gh run view 52967972600 --log
gh run download 52967972600 -n Ashbound-Android -D /tmp/ash091
apksigner verify --print-certs /tmp/ash091/Ashbound.apk
```

## Modified files

```
.github/workflows/android.yml
bosses/expansion_090/arena.gd
bosses/expansion_090/portrait.gd
camera/rig.gd
controls/mobile.gd
controls/test_mobile.gd
docs/.gdignore
docs/CAMERA_091.md
docs/COMBAT_READABILITY_091.md
docs/INTEGRATION_091.md
docs/MOBILE_CONTROLS_091.md
docs/camera_091/boss-after.png
docs/camera_091/boss-before.png
docs/camera_091/combat-after.png
docs/camera_091/combat-before.png
docs/camera_091/run_start-after.png
docs/camera_091/run_start-before.png
docs/camera_091/sanctuary-after.png
docs/camera_091/sanctuary-before.png
docs/camera_091/training-after.png
docs/camera_091/training-before.png
docs/camera_091/vertical-after.png
docs/camera_091/vertical-before.png
docs/capture091.gd
docs/combat-091/combat-1280.png
docs/combat-091/combat-1560.png
docs/combat-091/combat-1600.png
docs/combat-091/guard.png
docs/mobile-active.png
docs/mobile-idle.png
docs/qa091/boss-1280.png
docs/qa091/boss-1560.png
docs/qa091/boss-1600.png
docs/qa091/citadel-1280.png
docs/qa091/citadel-1560.png
docs/qa091/citadel-1600.png
docs/qa091/combat-1280.png
docs/qa091/combat-1560.png
docs/qa091/combat-1600.png
docs/qa091/frozen-1280.png
docs/qa091/frozen-1560.png
docs/qa091/frozen-1600.png
docs/qa091/loot-1280.png
docs/qa091/loot-1560.png
docs/qa091/loot-1600.png
docs/qa091/sanctuary-1280.png
docs/qa091/sanctuary-1560.png
docs/qa091/sanctuary-1600.png
docs/qa091/training-1280.png
docs/qa091/training-1560.png
docs/qa091/training-1600.png
docs/qa091/vertical-1280.png
docs/qa091/vertical-1560.png
docs/qa091/vertical-1600.png
encounters/field.gd
encounters/run_demo.gd
enemies/combat_adapter.gd
enemies/expansion_090/visual.gd
environment/biome.gd
environment/check.gd
exploration/chamber.gd
export_presets.cfg
hub/hall.gd
hub/refuge.gd
hub/test_refuge.gd
main.gd
persistence/test_save.gd
project.godot
settings/layout.gd
tests/camera/alignment.gd
tests/camera/capture.gd
tests/camera/test_camera.gd
tests/camera/test_hazards.gd
tests/combat.gd
tests/hud_smoke.gd
tests/legacy_fixture.gd
tests/readability.gd
training/session.gd
traversal/room.gd
traversal/test_traversal.gd
ui/hud.gd
vfx/combat.gd
visuals/biomes/environment.gd
visuals/enemy_visual.gd
visuals/expansion/creature.gd
visuals/monster_pack.gd
visuals/test_combat.gd
world/campaign.gd
```
