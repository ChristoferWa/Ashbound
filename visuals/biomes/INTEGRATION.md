# World art adapter

Use the following in the campaign's environment construction step when the new room catalog is wired in. The gallery runs independently. This change leaves the campaign and its original renderer intact.

```gdscript
const RoomArt = preload("res://visuals/biomes/environment.gd")
# Keep the art variable typed as RoomArt or untyped.
art = RoomArt.new()
art.z_index = -1
add_child(art)
if not art.configure_room(data, room_seed, camera_x):
    push_error("Unsupported biome")
# On camera movement
art.set_camera_x(camera_x)
```

Pass a dictionary with a one-based integer biome_id or one of these strings.

| ID | Key | Scenery |
|---|---|---|
| 1–4 | citadel, sewers, woods, crypt | Delegates to environment/biome.gd with ID minus one |
| 5 | frozen_bastion | Moonlit ramparts and snow |
| 6 | ember_depths | Foundries and molten channels |
| 7 | forsaken_cathedral | Rose windows and broken vaults |
| 8 | hollow_realm | Floating spires and an eclipse |

Unknown IDs return false and leave the current room intact. Use integer seeds. For 5–8 the positive remainder modulo three selects a matched middle and near panorama. The category key falls back to encounter_type. Boss, treasure and secret use the lowercase values `boss`, `treasure`, `secret` and display a suspended death crest, votive sun or hidden seal. Other encounters use the local landmark.

## Geometry and hazards

Use logical world pixels in the existing 640 × 360 view. width defaults to 1120 and ground_y to 300. Supply platforms and terrain as arrays of Rect2 or dictionaries containing bounds of type Rect2. Omit terrain for continuous ground. An explicit empty array draws no floor. The adapter clips tiles to positive bounds and never creates physics bodies. Call set_platforms(Array[Rect2]) for a changed ledge list. For a new terrain layout configure the room again. The legacy renderer retains its continuous floor and native ledges.

For 5–8 supply entrance (Vector2) and exits (array of Vector2) at the foot of each portal. Defaults sit 48 pixels inside the room edges. Pass hazards as positive bounds in descriptor order. After configuration, art.anchors[i] is a Marker2D at the corresponding center, already adjusted for horizontal camera scrolling. Attach only local visual children with origin at that center. Reattach after every configure_room call, which retires previous anchors and their children. Keep gameplay timing, warning cues in front of actors, hitboxes and damage under the hazard system. Background lava and particles are decorative.

Godot caches shared textures while referenced. Panoramas use nearest sampling at 2× and scroll at 12%, 47% and 82%. Static geometry draws on configuration or ledge changes. Ambient redraws run at 12 Hz with 28 motes and portal lights. No screen shader or real-time light pass is required.

## Gallery and checks

Run visuals/biomes/gallery.tscn with F6. Click the name to advance, the chevron to go back, Room to cycle compositions and the encounter label to cycle categories. Arrows pan to the doors. The first four biomes keep their legacy presentation.

```sh
godot --headless --import
godot --headless -s visuals/biomes/test.gd
# With a display, regenerate the four PNGs beside this file
godot -s visuals/biomes/capture.gd
```

## Artwork and attribution

The 52 scenery, tile and prop PNGs in assets/biomes/expansion are original pixel art created for Ashbound. The four gallery frames are Godot renders. All game resources are local.

The small portal-side detail uses the original packed [Tiny Dungeon 1.0](https://kenney.nl/assets/tiny-dungeon) atlas by Kenney (www.kenney.nl), released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The [pinned distribution](https://github.com/chaewonkong/tiny_dungeon/tree/fe4029e0d23eadf16e748f88193d19363f344ac4/assets/kenney_tiny-dungeon) supplied Tilemap/tilemap_packed.png and the accompanying [license](../../assets/third_party/kenney_tiny_dungeon/License.txt). Only license whitespace was normalized.
