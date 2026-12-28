extends RefCounted

const ROOT := "res://assets/third_party/gothicvania-cemetery/PNG/Sprites/"
const WINDUP := [0.75, 1.15, 0.52, 1.05]
const HEIGHT := [44, 40, 35, 88]
const PALETTE := [Color("c4eaff"), Color("d3baff"), Color("ffbdb0"), Color("ffd597")]

var kind: int
var frames: Array[Texture2D]
var death: Array[Texture2D]
var stride := 0.0
var death_time := 0.0
var facing := -1.0

func _init(type: int) -> void:
	kind = type
	frames = sequence(["skeleton-clothed", "skeleton", "hell-gato", "skeleton-clothed"][kind], 4 if kind == 2 else 8)
	death = sequence("enemy-death", 5)

func sequence(folder: String, count: int) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	for n in range(1, count + 1):
		textures.append(load(ROOT + "%s/%s-%d.png" % [folder, folder, n]))
	return textures

func advance(enemy: Dictionary, delta: float) -> void:
	if enemy.hp <= 0:
		death_time += delta
		return
	if enemy.dir != 0:
		facing = enemy.dir
	if enemy.hurt <= 0 and enemy.timer == 0:
		stride += delta * (13 if kind == 2 else 9)

func paint(canvas: Node2D, enemy: Dictionary, feet: Vector2) -> void:
	feet = feet.round()
	var height: float = HEIGHT[kind]
	if enemy.hp <= 0:
		var frame := int(death_time * 12)
		if frame < death.size():
			var size := death[frame].get_size() * (2 if kind == 3 else 1)
			canvas.draw_texture_rect(death[frame], Rect2(feet - size * Vector2(0.5, 1), size), false)
		return

	var charge := clampf(enemy.timer / WINDUP[kind], 0, 1)
	var strike := clampf((-enemy.timer - 0.32) / 0.23, 0, 1)
	var recoil := clampf(enemy.hurt / 0.16, 0, 1)
	var tint: Color = PALETTE[kind]
	tint = tint.lerp(Color(2.6, 1.25, 0.55), charge)
	if recoil > 0:
		tint = Color(4, 3, 3)
	var lean := roundf(strike * 8 - charge * 4 - recoil * 5)
	var texture := frames[int(stride) % frames.size()]
	var size := texture.get_size() * (height / 40 if kind != 2 else 1.0)
	var center := 22.0 if kind == 2 else 0.0
	canvas.draw_set_transform(feet + Vector2(facing * (lean - center), 0), 0, Vector2(-facing, 1))
	canvas.draw_texture_rect(texture, Rect2(Vector2(-size.x / 2, -size.y).round(), size.round()), false, tint)
	canvas.draw_set_transform(feet, 0, Vector2(facing, 1))
	weapon(canvas, Vector2(lean + 11, -height * 0.55).round(), charge, strike)
	canvas.draw_set_transform(Vector2.ZERO)
	var bar := feet - Vector2(16, height + 12)
	canvas.draw_rect(Rect2(bar, Vector2(32, 3)), Color("3a2831"))
	canvas.draw_rect(Rect2(bar, Vector2(32.0 * enemy.hp / enemy.max_hp, 3)), Color("c25858"))
	if charge > 0:
		canvas.draw_rect(Rect2(bar + Vector2(0, 4), Vector2(ceilf(32 * charge), 2)), Color("ffba52"))

func weapon(canvas: Node2D, hand: Vector2, charge: float, strike: float) -> void:
	if kind == 1:
		var bow := hand + Vector2(5, -6)
		for side in [-1, 1]:
			var tip := bow + Vector2(-6, side * 13)
			canvas.draw_polyline(PackedVector2Array([bow, bow + Vector2(-1, side * 7), tip]), Color("e6a658"), 2)
			canvas.draw_line(tip, bow - Vector2(6 + roundf(charge * 10), 0), Color("ffdfab"))
	elif kind == 0:
		var tip := hand + Vector2(4 + strike * 15, -16 - charge * 5 + strike * 16).round()
		canvas.draw_line(hand, tip, Color("b5d7dc"), 3)
		canvas.draw_rect(Rect2(hand - Vector2(4, 1), Vector2(9, 3)), Color("efbd64"))
