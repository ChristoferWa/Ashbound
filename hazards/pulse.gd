extends RefCounted

# A locked world-space footprint shared by attacks, traps and their warnings.
var center: float
var radius: float
var height: float
var damage: int
var effect: String
var warning: float
var duration: float
var age := 0.0
var spent := false

func _init(x: float, half_width: float, power: int, style: String, delay: float,
		lifetime := 0.14, clearance := 26.0) -> void:
	center = x
	radius = half_width
	damage = power
	effect = style
	warning = delay
	duration = lifetime
	height = clearance

func done() -> bool:
	return age >= warning + duration

func tick(game, delta: float, base_y := INF) -> void:
	if done():
		return
	age += delta
	if age < warning or spent:
		return
	if base_y == INF:
		base_y = game.GROUND
	if absf(game.hero.x - center) <= radius and game.hero.y > base_y - height and game.hero.y < base_y + 36:
		spent = true
		game.hurt_player(damage)

func paint(canvas: Node2D, floor_y: float, camera: float) -> void:
	if done():
		return
	var x := roundf(center - camera)
	var progress := minf(1, age / warning)
	var tint: Color = {
		"venom": Color("a3ef56"), "ember": Color("ff9046"),
		"wraith": Color("b8a4ff"), "bone": Color("96e3ff"), "rock": Color("e5b687"),
	}.get(effect, Color("f5e1bc"))
	paint_zone(canvas, Vector2(x, floor_y), radius, tint, progress)
	if effect == "wraith":
		# A spectral skull rises before the bone spears break the ground.
		var skull := Vector2(x, floor_y - roundf(28 * progress))
		canvas.draw_rect(Rect2(skull - Vector2(8, 10), Vector2(16, 10)), tint)
		canvas.draw_rect(Rect2(skull - Vector2(5, 0), Vector2(10, 4)), tint)
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(skull + Vector2(side * 4 - 2, -6), Vector2(4, 4)), Color("321941"))
	for i in range(-int(radius) + 3, int(radius), 9):
		var p := Vector2(x + i, floor_y - 5)
		var rise := 3 + posmod(i, 7)
		if effect == "rock":
			p.y -= (1 - progress * progress) * height
			canvas.draw_rect(Rect2(p - Vector2(4, 8), Vector2(8, 8)), tint)
			canvas.draw_rect(Rect2(p - Vector2(3, 7), Vector2(4, 2)), Color.WHITE)
		elif effect == "ember":
			var flame := rise + int(age * 20 + i) % 4
			if age >= warning:
				flame += 12
			canvas.draw_rect(Rect2(p.x - 2, p.y - flame, 5, flame), tint)
			canvas.draw_rect(Rect2(p.x, p.y - flame - 4, 2, 3), Color("ffde83"))
		elif effect == "venom":
			canvas.draw_rect(Rect2(p.x - 3, p.y - progress * rise, 6, 4), tint)
			if age >= warning:
				canvas.draw_rect(Rect2(p.x, p.y - fmod(age * 45 + rise, 17), 3, 3), tint)
		else:
			var h := int(height * 0.8) if age >= warning else int(5 * progress)
			canvas.draw_rect(Rect2(p.x - 3, p.y - h, 6, h), tint)
			canvas.draw_rect(Rect2(p.x - 1, p.y - h - 4, 2, 5), Color.WHITE)

# Fixed edges show where to dodge. The entire footprint pulses together.
static func paint_zone(canvas: Node2D, feet: Vector2, half_width: float, ink: Color, phase: float) -> void:
	var t := clampf(phase, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * cos(TAU * (t + t * t))
	var accent := ink.lerp(Color.WHITE, 0.15 + 0.45 * t)
	canvas.draw_rect(Rect2(feet - Vector2(half_width, 10), Vector2(half_width * 2, 10)),
		Color(ink, 0.12 + 0.14 * pulse + 0.12 * t))
	for side in [-1, 1]:
		var edge := feet + Vector2(side * half_width, 0)
		var tip := edge + Vector2(-side * 5, -12)
		for line_width in [4, 2]:
			var color := Color("271c36") if line_width == 4 else accent
			canvas.draw_line(edge, edge + Vector2.UP * 12, color, line_width)
			canvas.draw_line(edge + Vector2.UP * 12, tip, color, line_width)
