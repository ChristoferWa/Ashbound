extends Node2D

const Art = preload("res://arsenal/art.gd")
const RADII := [72.0, 52.0, 34.0, 79.0, 58.0, 55.0, 80., 86., 113., 46., 73., 78.]
const RUN := [Vector2(-16,-23), Vector2(-14,-25), Vector2(-17,-22),
	Vector2(-17,-24), Vector2(-17,-25), Vector2(-16,-22)]
const ATTACK := [Vector2(-20,-29), Vector2(-2,-26), Vector2(15,-27),
	Vector2(15,-27), Vector2(15,-27)]
var radius := 0.0
var weapon := 0
var tier := 0
var shield := -1
var grip := Vector2.ZERO
var offhand := Vector2.ZERO
var lag := 0.0
var angle := 0.0

func present(id: int, state: StringName, frame: int, guard: int) -> void:
	weapon = clampi(id, 0, 11)
	lag = 0.0
	radius = RADII[weapon]
	shield = guard
	grip = Vector2(-12, -23)
	angle = -2.22
	offhand = Vector2(13,-16)
	match state:
		&"run":
			grip = RUN[frame]
			offhand = [Vector2(7,-24),Vector2(6,-26),Vector2(13,-25),
				Vector2(15,-24),Vector2(17,-25),Vector2(13,-23)][frame]
		&"attack":
			offhand = [Vector2(7,-28), Vector2(1,-25), Vector2(6,-26),
				Vector2(6,-26), Vector2(6,-26)][frame]
			grip = ATTACK[frame]
			angle = [0.74, 1.21, 1.57, 1.69, 1.86][frame]
			if weapon >= 6:
				angle = Art.ANGLES[weapon-6][frame]
				lag = [-1.12,-.91,0.,.26,.58][frame]
			if weapon == 3:
				angle = 1.57
		&"jump":
			offhand = Vector2(23,-39) if frame == 0 else Vector2(25,-33)
			grip = Vector2(-9,-33)
			angle = 2.12 if frame == 0 else 2.43
		&"fall":
			offhand = Vector2(26,-42)
			grip = Vector2(-14,-42)
			angle = -2.72
	if state != &"attack" and weapon in [0,3,4,5]:
		angle = -1.92 if state != &"jump" else 1.94
	if state != &"attack" and weapon >= 6 and weapon != 9:
		angle = 1.81 if state == &"jump" else -1.79
		if weapon == 10:
			lag = -.30
	queue_redraw()

func _draw() -> void:
	Art.draw(self, weapon, grip, angle, lag, tier)
	if weapon == 9:
		Art.draw(self, weapon, offhand, 1.94 if angle < 0 else angle + .48, 0)
	elif weapon == 2 and shield < 0:
		Art.draw(self, weapon, offhand, 2.45 if angle < 0 else angle + .48, 0)
	if shield in [0,1]:
		draw_texture(Art.shield(shield), Vector2(4,-39))
	elif shield >= 2:
		var sprite := Art.shield(shield)
		draw_texture(sprite, Vector2(14,-25) - (sprite.get_size() / 2).floor())
