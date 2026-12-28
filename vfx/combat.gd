extends Node2D

const Game = preload("res://main.gd")
@onready var game := get_parent() as Game

func _physics_process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if game.attack_time > 0 and game.hp > 0:
		_trail()
	for spark in game.particles:
		var head: Vector2 = (spark.p - Vector2(game.camera_x, 0)).round()
		var tint: Color = spark.color
		var strength := minf(1, spark.life * 6)
		var tail: Vector2 = (spark.v * 0.065 * strength).round()
		draw_line(head - tail, head, Color(tint, strength * 0.6), 2)
		draw_rect(Rect2(head - Vector2.ONE, Vector2(5, 5)), Color(tint, strength * 0.23))
		draw_rect(Rect2(head, Vector2(2, 2)), tint.lightened(strength * 0.8))

func _trail() -> void:
	var pivot := game.hero - Vector2(game.camera_x - sin(game.elapsed * 90) * game.shake, 0)
	var spin := 0.0
	if game.dodge_time > 0:
		pivot = game.hero - Vector2(game.camera_x, 18)
		spin = game.facing * TAU * (1 - game.dodge_time / 0.2)
	draw_set_transform(pivot.round(), spin, Vector2(game.facing, 1))
	var phase := 1.0 - game.attack_time / game.attack_duration
	var angle := -1.6 + phase * 3.2
	var radius: float = [72, 52, 34][game.weapon]
	var tint := Color("78ffb4") if game.rarity else Color("83ddff")
	if game.combo == 3:
		tint = Color("ffae57")
	var origin := Vector2(7, -29)
	# Nested crescents narrow toward the oldest part of the swing.
	for i in range(12):
		var weight := (i + 1) / 12.0
		var start := angle - (1.0 - i / 12.0) * minf(1.25, phase * 3.2)
		var end := angle - (1.0 - weight) * minf(1.25, phase * 3.2)
		draw_arc(origin, radius - 5, start, end, 4, Color(tint, weight * 0.28), 19 * weight)
		draw_arc(origin, radius, start, end, 4, tint.lightened(weight * 0.65), 5 * weight)
		if i % 3 == 0:
			var mote := origin + Vector2.from_angle(start) * (radius + 8 - i)
			draw_rect(Rect2(mote.round(), Vector2(2, 2)), tint)
	draw_set_transform(Vector2.ZERO)
