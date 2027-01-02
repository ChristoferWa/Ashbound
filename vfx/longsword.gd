extends RefCounted

const Weapons = preload("res://combat/weapons.gd")
const Item = preload("res://items/item.gd")
const CENTER := Vector2(0, -28)

static func enabled(weapon: int, tier: int) -> bool:
	return weapon == Weapons.LONGSWORD and tier in [Item.Tier.EPIC, Item.Tier.LEGENDARY]

# The caller supplies the mirrored player transform. Drive the whole sweep from
# combat progress so hit stops, interruptions and pauses need no particle state.
static func draw(canvas: Node2D, phase: float, tier: int) -> void:
	var sun := tier == Item.Tier.LEGENDARY
	var edge := Color("ff8422") if sun else Color("af39ff")
	var core := Color("fff7a4") if sun else Color("ffbaff")
	var light := smoothstep(0.20, 0.39, phase) * (1.0 - smoothstep(0.52, 0.84, phase))
	if light <= 0:
		return
	# At 40% the blade is horizontal, 54 px from the player's center.
	var head := (phase - 0.4) * (7.2 if phase < 0.4 else 2.25)
	var span := minf(1.38 if sun else 1.18, (phase - 0.18) * 6.4)
	var tail := head - span
	var previous := CENTER + Vector2.from_angle(tail) * 48.0
	for i in range(1, 17):
		var t := i / 16.0
		var axis := Vector2.from_angle(tail + t * span)
		var point := CENTER + axis * (48.0 + 6.0 * t)
		var alpha := light * t
		var thickness := 1.0 + 5.0 * sin(t * 2.75)
		canvas.draw_line(previous, point, Color(edge, alpha * 0.35), thickness + 5)
		canvas.draw_line(previous, point, Color(edge, alpha), thickness)
		canvas.draw_line(previous, point, Color(core, light * sqrt(t)), 2.0)
		previous = point
	if sun:
		canvas.draw_arc(CENTER, 44, tail + span * 0.28, head, 12, Color(core, light * 0.76), 1.5)
		canvas.draw_arc(CENTER, 60, tail, head - span * 0.22, 14, Color(edge, light * 0.8), 1)
	else:
		var bolt := PackedVector2Array()
		for i in 12:
			var radius := 43.0 + (3.0 if i % 2 else -2.0) + sin(i * 5.2 + phase * 25) * 2
			bolt.append(CENTER + Vector2.from_angle(tail + span * i / 11.0) * radius)
		canvas.draw_polyline(bolt, Color(edge, light * 0.6), 4)
		canvas.draw_polyline(bolt, Color(core, light), 1.3)
	# Sparks shed along the outside edge. No gameplay RNG or per-hit nodes.
	for i in (12 if sun else 8):
		var age := (phase - 0.26 - i * 0.019) * 2.6
		if age <= 0 or age >= 1:
			continue
		var dir := Vector2.from_angle(-1.25 + i * 0.135)
		var p := (CENTER + dir * (50 + age * (18 + i % 4 * 5)) + Vector2(0, age * age * 18)).round()
		var tint := Color(core if i % 2 else edge, (1.0 - age) * light)
		canvas.draw_line(p, p + dir * (3 + i % 4), tint, 2)
		if sun and i % 3 == 0:
			canvas.draw_line(p - Vector2.UP * 3, p + Vector2.UP * 3, tint, 1)
			canvas.draw_line(p - Vector2.RIGHT * 3, p + Vector2.RIGHT * 3, tint, 1)
