# ASHBOUND 0.9.3 · Sewers, Woods and Crypt review

Branch feature/biomes-093 starts at feature/citadel-093,
da125ac0c6e5ba2a380bee2a21b28cf3522894fe. Remote HEAD and all 13 target
files matched that baseline before extraction. Integration commit
047a7379f339b18512441495dede5b88e194fc0e preserves the original assets in its parent.

## Delivery and changes

The owner supplied Claude's REPORT, simulated previews and ashbound-093-biomes.zip.
Verified SHA-256 2b134d1707695ecfdc428170965aea53cc41b704ce355d12296b63450617cf46,
CRC and the exact 13 expected project-relative paths. The author reports original
Python/NumPy/Pillow pixel art with concept images as references. The separate
art-generation source was not audited. All twelve PNGs remain byte-identical to
delivery. The three RGBA layers per biome measure 320×150 and the tile 64×48.
Skies are opaque. Across-wrap premultiplied RGBA column differences stayed within
the range of internal transitions on every texture.

Reviewed environment/biome.gd before execution. The supplied renderer adds
channel water, copper lamps and drips, woodland mist, leaves and moths, royal
banners, cyan flames and drifting dust. It continues the sky, midground and
near layers on climbs. The old tree-2.png and stone-2.png are still tracked.
The sewer wall is drawn to 96 world pixels below ground. Collision is unchanged.

One integration correction in the renderer. The original 24 px water margin
exposed the background at the lower right during fast pans at both aspect
ratios. FLOW_MARGIN now buffers 128 world pixels on both sides. Outlet and
reflection culling use the same bounds. The renderer records the last drawn
origin and refreshes the effects layer when a camera move consumes that margin.
Normal animation remains 12 Hz. Replaying the same pan eliminated the exposed
strip. No PNG edits, new nodes, changes to tests or gameplay tuning.

## Verification

Godot 4.5.1 stable f62fdbde1, Linux Xvfb, Mesa llvmpipe compatibility renderer.
New empty XDG_DATA_HOME per command. Import, the 13 suites listed in
[CITADEL_093.md](CITADEL_093.md) and 29 rendered alignment checks passed on
the original, as-delivered and corrected builds. No SCRIPT ERROR or Parse Error
in these runs. Same unsupported VSync warning under Xvfb. No environment preview
files were regenerated.

~~~bash
XDG_DATA_HOME=$(mktemp -d) godot --headless --import
for s in environment/check.gd visuals/biomes/test.gd tests/camera/test_camera.gd \
  tests/camera/test_hazards.gd tests/readability.gd tests/combat.gd \
  visuals/test_combat.gd visuals/characters/test_characters.gd release/test_ghost_sword.gd \
  tests/platform_melee.gd training/test_chamber.gd arsenal/test_arsenal.gd release/test_departure.gd
do
  XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s "$s"
done
XDG_DATA_HOME=$(mktemp -d) LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 --path . -s tests/camera/alignment.gd
bash tools/regression_092.sh
~~~

The broader inventory passed 52/52. It started before the channel correction
and finished after it. The entire targeted set was rerun on the final code.
The broader logs contain expected save fault injection, unreadable-directory
errors and the previously documented shutdown leaks. No script or parse failures.

## Visual evidence

Godot captures use the release router, world seed 601, generation 2, actual HUD,
mobile controls and enemies. The review harness moved the hero along scripted
paths in ordinary rooms 23/45/67 and climbed toward ledges in 24/45/74.
The camera rose from y 33 to 8/0/0 respectively. A separate stress pass extended
the test camera bounds to y −320 and followed the hero to camera y −241. No
shipping camera changes. Tested 640×360 and 800×360 with temporary EXPAND
for the latter to test the wider world area beyond the shipped letterbox.
No fallback #10101f pixels in 252 pan and stress frames. No obvious tile joins.
The plain dark band below the near layer at extreme height is visible but
acceptable as a low-detail backdrop. The real boss practice scene was also
rendered with its tint for encounters 40–43 at both sizes.

- Sewers-run-03 shows the staged green goblin near the overflow at the left of
  room 23. Low green-on-green contrast. The pale continuous floor separates
  the channel from playable space and the water sits inside the arched cutouts.
- Woods-run-02 shows Shade and an extra skeleton near the left roots in room 45.
  The brown skeleton is the hardest silhouette to read. Recheck on a phone.
- Crypt-run-20 at the right of room 67 shows one king at 20:9. The 800 px
  viewport covers about 873 world pixels at normal zoom, below the approximately
  920 needed for two complete effigies. Pillars can partially occlude the statue.
- Replayed the Fallen Citadel seed 601 reference, including Epic and Legendary
  attacks. All 151 PNGs matched the previous run byte for byte.

The evidence bundle also includes Combat.mp4, an independent gameplay run
with scripted right, jump and attack inputs, live enemy AI and 60 Hz simulation.
Godot.mp4 shows staged pans and climbs. Neither video uses the submitted mockups.

## Frame timing

The final comparison alternated original and corrected scripts and original
or new PNGs as ImageTextures in the same process, ABBA ABBA per biome.
Each 150-frame sinusoidal pan excluded 30 warmup frames, leaving 480 samples
per version per biome. Fixed 60 Hz simulation, 640×360, no capture during
sampling. Wall time between frame_post_draw callbacks includes host scheduling.
The following repeat was run after the wider inventory stopped.

| Biome | Version | Median ms | Mean ms | p95 ms | Mean draw calls |
|---|---|---:|---:|---:|---:|
| Sewers | Original | 9.860 | 12.130 | 23.889 | 84.75 |
| Sewers | Integrated | 11.440 | 13.918 | 25.888 | 84.75 |
| Woods | Original | 9.950 | 11.653 | 23.697 | 87.75 |
| Woods | Integrated | 10.937 | 13.205 | 24.565 | 94.50 |
| Crypt | Original | 10.089 | 11.870 | 23.643 | 89.75 |
| Crypt | Integrated | 11.258 | 13.512 | 26.263 | 86.75 |

All quiet medians fit 16.67 ms, but neither baseline nor integrated p95 did.
The following earlier comparison ran under concurrent test load.

| Biome | Version | Median ms | Mean ms | p95 ms | Mean draw calls |
|---|---|---:|---:|---:|---:|
| Sewers | Original | 15.43 | 21.68 | 45.43 | 84.75 |
| Sewers | Integrated | 18.89 | 26.32 | 49.84 | 84.75 |
| Woods | Original | 16.20 | 24.37 | 52.03 | 87.75 |
| Woods | Integrated | 17.10 | 25.10 | 49.53 | 94.50 |
| Crypt | Original | 16.26 | 23.68 | 48.69 | 89.75 |
| Crypt | Integrated | 18.26 | 25.70 | 49.80 | 86.75 |

All three integrated medians exceeded the 16.67 ms target under this load.
Sewers had the largest median increase. No physical Android device was available.
Profile on target hardware and check contrast before release approval.

## Isolated Android preview

Owner approved a disposable signing key for Alpha 2 only. The separate branch
alpha/093-2 at bbbddba001bf56612fedecbc4745d31f0ecc2d55 adds a practice
backdrop picker and an Epic Longsword preset. Use Training setup → Room →
Begin drill. This previews backgrounds in the fixed training hall geometry.
Campaign rooms retain their actual geometry. All five room choices and rarity
tiers were exercised in Godot after import. A first local preview launched
before texture import completed failed to preload character textures. The
finished import, repeat preview and CI succeeded.

[Build 53321047188](https://github.com/ChristoferWa/Ashbound/actions/runs/53321047188)
produced artifact 18473994195, expiry 2027-01-09 15:58:59 UTC. The verified APK
is com.christoferwa.ashbound.alpha2, 0.9.3-alpha.2, code 2, ARM64.
SHA-256 e0bad8ce4f3f6ea2a220c4232ba676cfa1454535f47423dc152b4f439b3065bd.
It has its own data and cannot be updated with another disposable key.
Production signing remains restricted to main. No release or merge.
