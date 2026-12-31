# ASHBOUND 0.9.1 interim integration

[Draft PR #34](https://github.com/ChristoferWa/Ashbound/pull/34) remains blocked. No camera bundle, PR text or before-after image was mounted. GitHub did not advertise the branch or serve a3d900de7ec7391772f663f1b7f4d318b7fa2969. No substitute camera or camera PR was created. #31 is excluded. Main remains unchanged.

## Revision and build

- Base f5e53af1b54409453ce5a9742ff9c220fc3a8b74
- #32 a0b3b2353fc531ff576feb3d0b42c1ac4ab41edb merged first as 8156efca945b445cf422302d991bd3698a8471f4. Mobile, traversal and departure passed.
- #33 fefc05fff1ac9311a0e2cb3e2671b89c2c9c5f33 merged second as f11157bffc3bc050927f97849e1e0c11d0dd9d5b. The sole conflict in controls/test_mobile.gd combined the persistent campaign, stick capture, shared attack and bash contacts, cancellation, preference reload and contextual item comparison. Mobile, readability, HUD smoke, both combat checks and departure passed after fixing a misplaced assertion.
- Final executable changes 34b3ba839852546b27c7f681b71889b52008a109. [Run 52951882691](https://github.com/ChristoferWa/Ashbound/actions/runs/52951882691) completed successfully. [Ashbound-Android 18324233691](https://github.com/ChristoferWa/Ashbound/actions/runs/52951882691/artifacts/18324233691) was unexpired at verification. Manifest com.christoferwa.ashbound, 0.9.1, code 13. The Android preset inherits project.godot. The old HUD version label is gone. See the draft PR for the subsequent documentation commit and its build.

## Headless results

Godot 4.5.1.stable.official.f62fdbde1. Main passed 32 of 39. The combined branch passed 40 of 40 including tests/readability.gd. No script or parse errors in the combined import or suite logs. Some headless fixtures report resource leaks at exit. Local editor sandbox socket warnings and missing Android SDK configuration did not affect the hosted export.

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

## Integration and risk

HUD layer 5 uses 43 logical pixels and leaves 46 at the right for the gear. Mobile layer 10 converts display insets through the inverse viewport screen transform, reserves 44 pixels, and uses viewport touch coordinates. The 84-unit pad keeps its 96-unit target. Enemy paint, warnings and world hit labels subtract camera_x once. Vertical movement currently comes from the game node. Warning progress reads existing anticipation and remaining time. No balance, generator, progression or campaign format changes.

The original traversal/room.gd enables a hazard only when its radius fits horizontally and its feet lie inside the vertical safe range below the 48-unit margin. hazards/field.gd resets offscreen state to REST. Extending that visibility test can advance more simultaneous timers and change encounters in biomes 5–8. Preserve the baseline activation envelope separately from rendering and compare seeded phase traces when the camera arrives. No hazard tuning was made. Zoom area, lookahead, raised floor, dead zones, bounds, rig ownership and transformed alignment remain unverified. CI runs both camera scripts when the camera directory arrives. Confirm alignment supports headless execution first.

## Runtime evidence

[24 original Godot frames](qa091/) at 1280×720, 1560×720 and 1600×720. [Capture script](capture091.gd) uses scripted campaign positions and enemies, a staged ice attack, a loot comparison, the router, training and the vertical traversal demo. These are Linux Mesa frames using the original camera. The demo has a gray upper backdrop. The HUD, gear and action circles remain separated. The pad reaches the hero's feet at the Frozen Bastion left spawn. Wide windows retain centered 16:9 content with 140 or 160 black pixels per side. No viewport rewrite.

## Signing and device checks

Run 52951882691 apksigner SHA-256 was b9806c48d57d1b4e898073ee9cf5530bf27de331339e96d2f4b0daf3c01ecb94. Historical downloads from 52778836470 and 52774584255 returned HTTP 403 at artifact storage. Hosted runners generate a debug keystore when absent. No credentials were changed. Different certificates block ordinary in-place updates. Uninstalling can erase local saves. Use a separate device or profile for playtests and protect existing data.

On Android check cutouts on both landscape orientations, thumb reach, simultaneous movement and attack, drop-through, cancellation during suspension, saved layouts after restart, boss warnings, dense labels, vertical tracking, and checkpoint resume after process death. No physical device test was performed.

## Reproduction

Run from each revision in a separate clean checkout with Godot 4.5.1 on PATH. The final inventory includes one additional test.

```bash
git diff --name-only f5e53af1b54409453ce5a9742ff9c220fc3a8b74 HEAD
export XDG_CONFIG_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d)
XDG_DATA_HOME=$(mktemp -d) godot --headless --editor --import --quit >import.log 2>&1
git ls-files '*.gd' | grep -E '(^tests/|/test[^/]*\.gd$|abilities/smoke|environment/check)' | grep -v legacy_fixture |
while read -r s; do
  log=$(mktemp)
  XDG_DATA_HOME=$(mktemp -d) timeout 150 godot --headless -s "$s" >"$log" 2>&1
  echo "$? $s $log"
  grep -E 'SCRIPT ERROR|Parse Error' "$log"
done
grep -E 'SCRIPT ERROR|Parse Error' import.log
mkdir -p docs/qa091
Xvfb :92 -screen 0 1700x800x24 -nolisten tcp &
DISPLAY=:92 XDG_DATA_HOME=$(mktemp -d) godot --rendering-method gl_compatibility --audio-driver Dummy -s docs/capture091.gd
gh workflow run android.yml --ref integration/mobile-091
gh run view 52951882691 --log
gh run download 52951882691 -n Ashbound-Android -D /tmp/ash091
apksigner verify --print-certs /tmp/ash091/Ashbound.apk
```

## Modified files

```
.github/workflows/android.yml
bosses/expansion_090/portrait.gd
controls/mobile.gd
controls/test_mobile.gd
docs/.gdignore
docs/COMBAT_READABILITY_091.md
docs/MOBILE_CONTROLS_091.md
docs/combat-091/combat-1280.png
docs/combat-091/combat-1560.png
docs/combat-091/combat-1600.png
docs/combat-091/guard.png
docs/mobile-active.png
docs/mobile-idle.png
encounters/field.gd
encounters/run_demo.gd
enemies/combat_adapter.gd
enemies/expansion_090/visual.gd
environment/check.gd
export_presets.cfg
persistence/test_save.gd
project.godot
settings/layout.gd
tests/combat.gd
tests/hud_smoke.gd
tests/legacy_fixture.gd
tests/readability.gd
ui/hud.gd
vfx/combat.gd
visuals/enemy_visual.gd
visuals/expansion/creature.gd
visuals/monster_pack.gd
visuals/test_combat.gd
docs/INTEGRATION_091.md
docs/capture091.gd
docs/qa091/*.png
```
