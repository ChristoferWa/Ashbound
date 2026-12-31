# Camera 0.9.1

The camera shows 19% more world area and rests the floor above the thumb
controls. Combat, saves, room data and generators are unchanged.

| | 0.9.0 | 0.9.1 |
|---|---|---|
| Visible world | 640 × 360 | 698 × 393 |
| Floor on screen (y of 360) | 300 | 245 |
| World shown ahead, running right | about 344 px | about 364 px |
| World shown ahead, running left | about 244 px | about 364 px |
| Vertical scroll | tall rooms only | all campaign rooms |

The default 96-unit joystick target covers y 264 to 360. In 0.9.0 it hid the hero at every room
entrance. The hero now stands above it.

## Screenshots

Frames from the running game at 1280 × 720, same seed and hero position.

| 0.9.0 | 0.9.1 |
|---|---|
| ![](camera_091/run_start-before.png) | ![](camera_091/run_start-after.png) |
| ![](camera_091/combat-before.png) | ![](camera_091/combat-after.png) |
| ![](camera_091/boss-before.png) | ![](camera_091/boss-after.png) |
| ![](camera_091/vertical-before.png) | ![](camera_091/vertical-after.png) |
| ![](camera_091/sanctuary-before.png) | ![](camera_091/sanctuary-after.png) |
| ![](camera_091/training-before.png) | ![](camera_091/training-after.png) |

## Ownership

`camera/rig.gd` is the only code that moves or scales the world. Every scene
based on `main.gd` has one as `game.camera`. There is no Camera2D: world
drawing already subtracts `camera_x`, so adding one would apply it twice.

The view is applied in two steps:

1. World drawing subtracts `game.camera_x`, as before.
2. The scene root's transform applies zoom and vertical scroll.

Do not write to the root's `position` or `scale`.

## Configuration

All tuning is in the constants at the top of `camera/rig.gd`.

| Constant | Value | Meaning |
|---|---|---|
| `ZOOM` | 11/12 | Lower shows more. |
| `FLOOR_LINE` | 0.68 | Height of the floor on screen at rest. |
| `HERO_LINE` | 0.43 | Height the hero is framed at when climbing. |
| `LOOKAHEAD`, `LOOK_RATE`, `LOOK_SPEED` | 56, 2.5, 40 | View shift in the running direction. Turning on the spot does not move it. |
| `DEAD_ZONE` | 18 × 44 | Half extents. Vertical applies in the air, so floor jumps do not scroll. |
| `FOLLOW_RATE` | 8 × 7 | Easing, independent of frame rate. |
| `HEADROOM`, `FOOTROOM` | 96, 24 | The hero never gets closer to the top or bottom. |

## API

| Member | Use |
|---|---|
| `camera.world_to_screen(p)` | World to viewport coordinates, for touch, CanvasLayers and `mobile.safe`. |
| `camera.screen_to_world(p)` | The inverse. |
| `camera.view_rect()`, `view_size()` | Visible world rectangle and size. |
| `camera.screen_space()` | Transform for screen-space drawing by a world node, see below. |
| `camera.zoom`, `camera.position` | Read only. |
| `camera.enter(host, area, floor_y)` | New room or scene. Cuts to the hero. |
| `camera.cut(host)` | After a teleport. |
| `game.camera_x` | Read as before. Assigning still works and cuts to that x. |

## Bounds

Campaign rooms use the room's `width` and `ground_y`, the traversal ceiling at
the top and the 180 px of painted ground at the bottom. The Sanctuary uses the
hall's size. The Training Chamber is exactly one screen, so it keeps zoom 1 and
never scrolls. Rooms smaller than the zoomed view always do.

## Transitions

`enter()` runs for every campaign room, and each scene has its own camera.
New run, travel, boss rooms, Continue, Training Chamber and Sanctuary therefore
start without leftover scroll, lookahead or easing.

## For the other 0.9.1 work

- **HUD:** `HUD` stays in screen space because the rig gives it the inverse
  transform. `hud.gd` no longer sets its own position, and must not. If the HUD
  becomes a CanvasLayer the rig leaves it alone.
- **Mobile controls:** nothing changes, they are a CanvasLayer. The rig reads
  `Mobile.safe` to keep the hero visible. If the joystick moves up or grows,
  adjust `FLOOR_LINE`.
- **Combat visuals:** draw at `point - Vector2(camera_x, 0)` on the root or a
  child of it. Never multiply by zoom.
- **Screen text from a world node**, such as VANQUISHED:

  ```gdscript
  draw_set_transform_matrix(camera.screen_space())
  # Draw in viewport coordinates.
  draw_set_transform_matrix(Transform2D.IDENTITY)
  ```
- **World labels on a CanvasLayer**, if added: position them with
  `camera.world_to_screen()` every frame. Damage numbers currently draw in world space.

## Tests

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --import
godot --headless --path . -s tests/camera/test_camera.gd
godot --headless --path . -s tests/camera/test_hazards.gd
xvfb-run godot --path . --rendering-driver opengl3 --resolution 640x360 -s tests/camera/alignment.gd
xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/camera/capture.gd -- <directory>
```

`alignment.gd` draws one object at a time and compares its pixels with
`world_to_screen()`: projectile, particle, hit flash, ground drop, parry arc,
every trap and hazard warning, a boss zone and the boss nameplate.

## Limits and risks

- **Wide phones still get black bars.** The project letterboxes to 16:9. The
  camera is tested at 19.5:9 and 20:9 and fills them if `window/stretch/aspect`
  becomes `expand`, but the HUD bar and the Training Chamber are 640 px wide and
  must be adapted first.
- **Pixels are not all the same size.** At 1080p one world pixel covers 2.75
  screen pixels. A zoom that keeps them even would be 1 or 2/3.
- Hazards at the edge can be visible before their timers start. The rig
  reproduces the 0.9.0 activation window independently from rendering.
- Labels on enemy attacks are 8% smaller.
- Not tested on an Android device.
- Android CI runs tracking and hazard checks headlessly and alignment under Xvfb.
