# Fallen Citadel · visual review

Branch feature/citadel-093 starts at feature/longsword-093 commit
ad749da868b8e87a77913881daa4038064561406. That parent preserves the original
four PNGs and renderer. This is a review of the first biome only.

## Provenance and integration

The project owner supplied Claude's Ashbound-citadel-grafik.zip, SHA-256
653354c979d56d02d3aa9cddaf66fd6d6fe716e9166477140ef30ada715127c0.
The handoff used the existing game assets, a gameplay frame and a generated
art-direction reference. The archive contained exactly four RGBA PNGs and
environment/biome.gd. The three 320×150 layers and 64×48 tile are byte-for-byte
the supplied files. The archive did not include separate licensing documentation.

Compared with the supplied renderer, the review uses positive modulo for fog
phase and length, integer half-speed flame indices and enough left padding
for the longest drifting strip. Negative cell indices now produce ages 0–479.
Fog opacity peaks at 0.20 and 0.13. Ash uses ages 0–159 and peaks at 0.5.
The pinned sky repeats its last row below the texture to cover camera climbs.
Effects reuse the existing 12 Hz layer, three short fog strips per visible
padded interval and the existing 13 particle slots per torch. No extra nodes,
lights, physics, RNG or per-particle timers. Other biomes retain their paths.

## Runtime review

Godot 4.5.1 stable f62fdbde1, Linux Xvfb, Mesa llvmpipe OpenGL compatibility,
640×360. The two gameplay recordings used the release router and a fresh
campaign with world seed 601, generation 2, first Citadel combat room.
The review harness stepped the normal physics callback at 60 Hz with right
held, jumps at ticks 21/39 and 148/166, Epic and Legendary equips at 98/204
and attacks at 105/128/210/233/256. Alternate frames were saved at 30 fps.
The position, enemy count and attack timer traces matched at 30-tick intervals.
The camera traversed x 0–420. An additional staged upper-ledge view used
seed 601 room index 2 at hero (545,118). These are game renders with scripted
inputs, not Android recordings.

- No exposed joins observed during panning. Across-wrap premultiplied RGBA
  column differences were within the range of internal transitions on all
  four textures. Edges need not be identical pixel columns.
- Sky coverage was additionally stressed at offsets x 0/210/420 and y
  0/−64/−140. No fallback-color pixels appeared in the sampled gameplay band.
- Light platform lips stayed distinct from the arch silhouettes. Three enemies,
  arrow warning, projectile, Thrust and both sword effects remained visible.
  Dark figures can overlap the existing background statue. Check contrast on a phone.
- Isolated effect frames 40 and 48 showed ash descending from y 242 to 250,
  embers rising from 183 to 167 and the fog edge moving from x 119 to 121.
  The replay shows torch flicker. No manual playing session or device GPU timing.

## Rendering cost

Same process and scene, VSync off, fixed 60 Hz simulation, no image capture
during sampling. Swapped old and new renderers in ABBA ABBA order with their
own PNGs loaded as ImageTextures. Repeated the same sinusoidal pan per block.
Excluded the first 30 of 150 frames in every block. Measured wall time between
frame_post_draw callbacks, including engine work and host scheduling.

| 480 samples per version | Original | Fallen Citadel |
|---|---:|---:|
| Median ms | 14.594 | 14.687 |
| Mean ms | 15.178 | 16.086 |
| 95th percentile ms | 22.326 | 24.164 |
| Mean draw calls | 88.75 | 88.75 |

Median increased 0.6%, mean 6.0% and p95 8.2%. Software rendering is noisy.
Both p95s exceed the 16.67 ms frame budget. Profile on target Android hardware
before extending the treatment to additional rooms or biomes.

## Regression record

Fresh XDG_DATA_HOME per command. Editor import passed. Each of these 13 suites
passed with godot --headless --path . -s followed by the script path.

- environment/check.gd
- visuals/biomes/test.gd
- tests/camera/test_camera.gd (1,904 checks)
- tests/camera/test_hazards.gd (7,200 samples)
- tests/readability.gd
- tests/combat.gd
- visuals/test_combat.gd
- visuals/characters/test_characters.gd (416 frames)
- release/test_ghost_sword.gd
- tests/platform_melee.gd (4,591 checks)
- training/test_chamber.gd
- arsenal/test_arsenal.gd
- release/test_departure.gd

tests/camera/alignment.gd passed 29 rendered checks at 640×360 with
--rendering-driver opengl3 --audio-driver Dummy under Xvfb. No SCRIPT ERROR
or Parse Error in the verified runs. This was targeted review, not a release build.
