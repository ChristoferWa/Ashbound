# Fallen Citadel

Run room_0.tscn, room_1.tscn or room_2.tscn with F6 in Godot 4.5.1.
Each standalone scene uses the existing GothicVania Cemetery CC0 textures.
The game entry point still draws its own opaque placeholder scenery.

## Integration

When integrating into the gameplay renderer, remove only the initial scenery
and platform drawing in main.gd's _draw(), stopping before the drops loop.
Keep actors, effects, HUD, collision and camera calculations intact.
After load_room() builds the platforms, replace the previous art child
with the selected instance. Keep the parent at screen origin.

```gdscript
# Declare var art at class scope.
if is_instance_valid(art):
    art.free()
art = load("res://environment/room_%d.tscn" % room).instantiate()
art.z_index = -1
add_child(art)
art.set_platforms(platforms)
art.set_camera_x(camera_x)
```

Call set_camera_x(camera_x) again after each camera update. Supply the existing
smoothed offset in logical pixels (0–480). Each layer rounds independently.
No Camera2D or physics nodes are created. set_platforms takes a snapshot of
the Array[Rect2] in world coordinates after the scene is ready. Refresh it
only when geometry changes. Rooms 0 and 1 default to the three 12 px ledges.
Room 2 has none. The floor is at y=300 across 1120 px, viewed at 640×360.

Static draw lists move by transform. Only the fire layer redraws at 12 Hz,
with 48 ash motes and three sparks per torch. Torches share a radial gradient
within each room. There are no light passes, shadows or per-particle nodes.
Profile on Android hardware before setting a frame budget.

After importing the project, run `godot --headless --script environment/check.gd`
from the project root to compare previews against gameplay room data and
check camera alignment.
