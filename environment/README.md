# Ashbound 0.6.0 environments

| ID | Scene | Godot 4.5.1 GL Compatibility capture |
| --- | --- | --- |
| 0 · The Fallen Citadel | room_0.tscn | ![Ruined ramparts and banners](previews/citadel.png) |
| 1 · The Hollow Sewers | room_1.tscn | ![Drain grates and toxic water](previews/sewers.png) |
| 2 · The Ashen Woods | room_2.tscn | ![Layered trees and drifting wisps](previews/woods.png) |
| 3 · The Forgotten Crypt | room_3.tscn | ![Catacombs with blue fire](previews/crypt.png) |

The existing loader selects scenes 0 through 2 and supplies its own platforms.
Scene 3 is available for F6 or direct configuration. No new gameplay room
is added. Captures use the same sample ledges across biomes for comparison.

## Integration

Attach the renderer to a screen-space parent behind the actors. Use logical
pixels, with world-space rectangles and the positive camera scroll distance.
The gameplay owner supplies collision geometry and handles progression.

```gdscript
const EnvironmentArt = preload("res://environment/biome.gd")
var art := EnvironmentArt.new()

func show_room(biome_id: int, width: float, ground_y: float,
        platforms: Array[Rect2], camera_x: float) -> void:
    art.configure(biome_id, width, ground_y, platforms, camera_x)
    if not art.is_inside_tree():
        art.z_index = -1
        add_child(art)
```

Call `art.set_camera_x(camera_x)` after camera updates. The caller bounds
scroll to the room. Use `art.set_platforms(platforms)` to replace the snapshot
or configure again to change biomes. Width must be positive. Empty platform
lists work. The ground extends to the viewport bottom. Scenery repeats every
640 logical pixels and anchors 300 pixels of art above the floor.

Three cached scenery layers scroll at 12%, 47% and 82%. Surfaces and effects
scroll at full speed. Each transform rounds independently. Terrain clips the
last tile to the rounded rectangle edges. Only effects redraw at 12 Hz, with
visible groups of 13 motes, one shared gradient texture and no light passes,
physics nodes or shaders. Static draw commands scale with room length.
Android hardware performance remains unmeasured.

## Verification

Run from the project root using Godot 4.5.1. The last command requires a
display and rewrites the four PNGs after checking the solid top rows.

```sh
godot --headless --import
godot --headless -s environment/check.gd
godot --rendering-method gl_compatibility --resolution 640x360 -s environment/capture.gd
```

## Artwork and redistribution

The 16 sky, midground, near and tile PNGs under `assets/biomes/` are original
pixel artwork for this project. The previews include three existing sprites
from Luis Zuno (@ansimuz), [GothicVania Cemetery](https://opengameart.org/content/gothicvania-cemetery-pack).
Godot imports the PNGs directly from the repository's existing Environment/sliced-objects
folder. Citadel uses statue.png, Woods uses tree-2.png and Crypt uses stone-2.png.
The [creator's bundled terms](../assets/third_party/gothicvania-cemetery/LICENSE.txt)
dedicate the artwork to the public domain under CC0 1.0, permitting reuse,
modification and redistribution including commercial use. Credit is optional.
The separate music license does not apply to these sprites. No audio or demo
files are imported by this renderer.
