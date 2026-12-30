extends "res://hazards/pulse.gd"

var floor_y := 0.0
var projectile := false
var start := Vector2.ZERO
var finish := Vector2.ZERO
var position := Vector2.ZERO
var tint := Color.WHITE


func _init(at: Vector2, width: float, power: int, color: Color, tell: float, lifetime: float, clearance: float) -> void:
	super(at.x, width, power, "rock", tell, lifetime, clearance)
	floor_y = at.y
	tint = color


func launch(from: Vector2, aim: Vector2, speed: float) -> void:
	projectile = true
	start = from
	position = start
	var direction := start.direction_to(aim)
	if direction.is_zero_approx():
		direction = Vector2.LEFT
	finish = start + direction * 430
	duration = 430 / speed


func tick(game, delta: float, _base_y := INF) -> void:
	if done():
		return
	age += delta
	if age < warning or spent:
		return
	if projectile:
		var old := position
		position = start.lerp(finish, clampf((age - warning) / duration, 0, 1))
		var body: Vector2 = game.hero - Vector2(0, 23)
		var nearest := Geometry2D.get_closest_point_to_segment(body, old, position)
		if nearest.distance_to(body) > 12 + radius:
			return
	elif absf(game.hero.x - center) > radius or game.hero.y < floor_y - height or game.hero.y > floor_y + 12:
		return
	spent = true
	game.hurt_player(damage)


func paint(canvas: Node2D, _floor: float, camera: float) -> void:
	if done() or spent:
		return
	var offset := Vector2(camera, 0)
	if projectile:
		if age < warning:
			canvas.draw_dashed_line(start - offset, finish - offset, Color(tint, .65), 2, 6)
			canvas.draw_circle(start - offset, 3 + 5 * age / warning, tint)
		else:
			var p := position - offset
			canvas.draw_line(p - start.direction_to(finish) * 21, p, Color(tint, .7), 4)
			canvas.draw_circle(p, radius, tint)
			canvas.draw_circle(p, radius * .55, Color.WHITE)
		return
	var corner := Vector2(center - radius - camera, floor_y)
	var size := Vector2(radius * 2, 4)
	var progress := minf(1, age / warning)
	canvas.draw_rect(Rect2(corner - Vector2(0, 4), size), Color("832b47"))
	canvas.draw_rect(Rect2(corner - Vector2(0, 4), size * Vector2(progress, 1)), Color("ffdb75"))
	for x in [0.0, size.x]:
		canvas.draw_rect(Rect2(corner + Vector2(x, -10), Vector2(2, 10)), tint)
	if age >= warning:
		for i in range(0, int(size.x), 5):
			var rise := height * (.58 + .4 * sin(age * 20 + i))
			canvas.draw_rect(Rect2(corner + Vector2(i, -rise), Vector2(4, rise)), tint)
