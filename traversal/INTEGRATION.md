# Traversal and hazard integration

Open `res://traversal/demo.tscn` in Godot 4.5.1. Tap the biome name
to cycle four isolated fixtures using the installed backgrounds and enemy
rosters. Take the floor or double jump up the stairs and reverse direction
in the shaft. Hold the configured joystick down past 55% and press Jump to
drop one level. Keyboard equivalents are S or Down plus Space. The demo
uses the campaign movement stack without a profile or save service.

Run from the project root with Godot 4.5.1

```sh
godot --headless --import
godot --headless -s traversal/test_traversal.gd
godot --headless -s release/test_departure.gd
```

## Room contract

The expanded campaign supplies biome IDs 5–8. Stable 0.8.0 still selects
its original four biomes. World coordinates use pixels, positive Y down,
feet as origins and seconds for time. Keep the continuous ground, current
1120×300 room width and floor Y, and the 640×360 logical viewport.
`world/campaign.gd` calls `traversal.configure(self, data)` after spawning
actors and creating the environment, on entry and restore. Every call
discards temporary state. No checkpoint fields or global RNG calls are needed.

`Room.descriptors(data)` reads numeric biome_id, room_seed (fallback
room_id.hash()), encounter_type, platforms (Rect2 array), width, ground_y
and hazards (type and bounds). Marker centers select floor X. Known field
types pass through. Generic markers rotate through the biome row by seed
and marker index. Odd platform indices get the seeded specialty surface.
Explicit data.traversal replaces both defaults. The old trap list is cleared
for managed rooms so there is only one damage source per marker.

| ID | Key | Surface types | Field types |
| --- | --- | --- | --- |
| 5 | frozen_bastion | ice, frozen | icicle, frost |
| 6 | ember_depths | moving | lava, vent, embers |
| 7 | forsaken_cathedral | stone | chandelier, spikes, sigil |
| 8 | hollow_realm | phase, floating | eruption, gravity |

Example custom descriptor in a room with four ledges

```gdscript
data.platforms = [Rect2(165,240,110,12), Rect2(260,180,120,12),
	Rect2(370,120,130,12), Rect2(485,60,130,12)]
data.traversal = {
	"overrides": {
		1: {"type":"moving", "path":Vector2(36,0), "period":4.0},
		2: {"type":"stone"},
		3: {"type":"solid"}
	},
	"safe_zones": [Rect2(450,235,180,70)],
	"hazards": [{"type":"vent", "feet":Vector2(750,300),
		"warning":1.2, "active":0.4, "cooldown":3.0}]
}
```

* `features.vertical` also enables tracking for ordinary one-way stacks.
  Platforms default to one_way. Surface.rect is live, start is the original
  Rect2, previous is the last physics step and available gates collision.
  Only solid blocks sides, heads, shots and Shadowstep. All others allow
  upward travel and controlled drops. Moving and floating paths are round
  trips from start to start + path with period ≥2.4 s. Keep swept areas
  clear of solids, doors and spawn points. Leave at least 40 px headroom.
* Frozen and stone crack for 0.82 s on player contact and recover in 2.3 s.
  Phase is solid for 70% of its period with a flashing 0.7 s warning.
  Leave a permanent escape route. Aim for 55–70 px double-jump rises
  and overlapping horizontal spans. Keep mandatory landings clear using
  safe_zones. Boss and service rooms get no automatic overlays.
* `spawn_points.player` and each Vector2 in exits reserve landing space.
  Hazard footprints inside those buffers, within 48 px of side boundaries
  or too near another field are discarded. Keep spawn and doors on ground.
  Room entry starts with one second of grace and a new warning. Leaving
  the viewport cancels activation. The yellow bar fills before a live hit.
  `hazards/field.gd` TYPES defines warning, duration, recovery, damage,
  radius, height and tint. Overrides can extend warning or recovery and
  shorten activity. Frost affects traction and gravity scales acceleration
  to 72%. Damaging fields consume one contact per cycle including dodges
  and parries. Only hurt_player receives damage. No enemy hits are emitted.
* Enemy descriptors use position.y at the walkable top and position.x
  within the span. Keep spawn order stable. Unsupported heights fall back
  to ground. AI writes desired X during tick. The adapter then applies
  carry, limits and falling. Read EnemyKinds.feet(enemy, game.GROUND) for
  feet. Species 13-28 keep them in enemy.y and floor_y is only the floor
  below them. Use traversal.support(feet) for a ledge, limit_x(feet, target, margin)
  for movement and blocked(a,b) for solid line tests. One-way platforms
  permit shots. Exit resolution remains with the campaign.
* Renderers draw static ledges via set_platforms. The host paints dynamic
  surfaces and fields. Screen coordinates subtract (camera_x, camera_y).
  set_camera_y is optional for background parallax. Keep HUD and touch
  UI in screen space. Physics never samples art or layer positions.
