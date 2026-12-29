extends Node2D

const Art = preload("res://arsenal/art.gd")
const COLORS := [Color("c4bcb0"), Color("7fe096"), Color("67caff"), Color("da94ff"), Color("ffba4a")]
var game
var pose
var clock := 0.0


func _process(delta: float) -> void:
	if pose.is_visible_in_tree():
		clock += delta
		queue_redraw()


func _draw() -> void:
	var tier: int = game.rarity
	if pose.shield >= 0:
		var shield = game.gear.current(1)
		if shield and shield.rarity > 0:
			var ink: Color = COLORS[shield.rarity]
			var boss := Vector2(14,-25)
			draw_arc(boss, 6, 0, TAU, 8, ink, 1)
			for i in shield.rarity - 1:
				draw_rect(Rect2(boss + Vector2(-1, -8 + 4*i), Vector2(2,3)), ink)
			if shield.rarity == 4:
				draw_arc(boss, 8, clock, clock + 1.6, 6, ink.lightened(.3), 1)
	if tier == 0:
		return
	var tint: Color = COLORS[tier]
	var length := float(Art.texture(pose.weapon).get_height() - 8)
	draw_set_transform(pose.grip.round(), pose.angle)
	if pose.weapon == 10:
		length = 20
	draw_line(Vector2(0,-3), Vector2(0,-length * .85), tint, 1)
	if tier == 4:
		for y in [6, 10, 14]:
			draw_line(Vector2(-2,-y), Vector2(2,-y-2), tint.lightened(.4), 1)
	if tier >= 2:
		var center := Vector2(0, -length * .55)
		draw_polyline(PackedVector2Array([center + Vector2.UP * 4, center + Vector2.RIGHT * 3,
			center + Vector2.DOWN * 4, center + Vector2.LEFT * 3, center + Vector2.UP * 4]), tint, 1)
	if tier >= 3:
		# Analytic motes never consume gameplay randomness.
		for i in (7 if tier == 4 else 3):
			var phase := fmod(clock * .9 + i * .37, 1.0)
			var p := Vector2(sin(i * 5 + clock * 3) * 6, -length * phase)
			draw_circle(p, 1.3, Color(tint, sin(phase * PI)))
