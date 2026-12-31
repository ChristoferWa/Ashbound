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
	# Hold the extended wrist throughout windup and release.
	var pose := 0 if enemy.timer != 0 else int(stride) % frames.size()
	var texture := frames[pose]
	var size := texture.get_size() * (height / 40 if kind != 2 else 1.0)
	var center := 22.0 if kind == 2 else 0.0
	canvas.draw_set_transform(feet + Vector2(facing * (lean - center), 0), 0, Vector2(-facing, 1))
	canvas.draw_texture_rect(texture, Rect2(Vector2(-size.x / 2, -size.y).round(), size.round()), false, tint)
	if kind != 2:
		var hand: Vector2 = HANDS[pose] * (height / 40)
		hand.x = facing * (lean + hand.x)
		weapon(canvas, feet + hand.round(), charge, strike, Color.WHITE.lerp(tint, 0.42))
	canvas.draw_set_transform(Vector2.ZERO)
	if kind == 3 and canvas.has_node("HUD"):
		return
	var bar := feet - Vector2(16, height + 12)
	canvas.draw_rect(Rect2(bar, Vector2(32, 3)), Color("3a2831"))
	canvas.draw_rect(Rect2(bar, Vector2(32.0 * enemy.hp / enemy.max_hp, 3)), Color("c25858"))
	if enemy.has("brain"):
		warning(canvas, enemy.brain, bar + Vector2(16,5))
	elif charge > 0:
		canvas.draw_rect(Rect2(bar + Vector2(0, 4), Vector2(ceilf(32 * charge), 2)), Color("ffba52"))

const Armory = preload("res://visuals/armory.gd")
# Leading wrist relative to bottom center, in unscaled skeleton pixels.
const HANDS := [
	Vector2(14, -21), Vector2(12, -14), Vector2(8, -9), Vector2(14, -21),
	Vector2(14, -17), Vector2(9, -11), Vector2(14, -19), Vector2(14, -14)
]

func weapon(canvas: Node2D, hand: Vector2, charge: float, strike: float, tint: Color) -> void:
	if kind == 1:
		canvas.draw_set_transform(hand, 0, Vector2(facing, 1))
		canvas.draw_texture(Armory.BOWS[ceili(charge * 2)], Vector2(-18, -17), tint)
	elif kind == 0:
		Armory.draw(canvas, 6, hand, 0.39 - charge * 0.95 + strike * 1.23, 1.1, facing, tint)

# Read the attack clock directly, including freezes, interrupts and haste.
static func warning_progress(ai) -> float:
	if ai.state != ai.State.WINDUP or ai.anticipation <= 0:
		return -1.0
	return clampf(1.0 - ai.remaining / ai.anticipation, 0, 1)

static func warning(canvas: Node2D, ai, anchor: Vector2) -> void:
	var progress := warning_progress(ai)
	if progress < 0:
		return
	var edge := anchor.round() - Vector2(18,0)
	canvas.draw_rect(Rect2(edge - Vector2(1,1), Vector2(38,6)), Color("130d19"))
	canvas.draw_rect(Rect2(edge,Vector2(36,4)), Color("b93139"))
	canvas.draw_rect(Rect2(edge,Vector2(36*progress,4)), Color("ffdf76"))
	canvas.draw_rect(Rect2(edge+Vector2(35,0),Vector2(1,4)), Color.WHITE)
