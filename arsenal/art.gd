extends RefCounted

const Armory = preload("res://visuals/armory.gd")
const Weapons = preload("res://combat/weapons.gd")
# Same 21x42 canvas and wrist pivot for all five Item.Tier values.
const LONGSWORDS := [
	Armory.WEAPONS[Weapons.LONGSWORD],
	preload("res://assets/armory/longsword/uncommon.png"),
	preload("res://assets/armory/longsword/rare.png"),
	preload("res://assets/armory/longsword/epic.png"),
	preload("res://assets/armory/longsword/legendary.png"),
]
const TIERED := {
	Weapons.DAGGERS: [
		preload("res://assets/armory/daggers/common.png"),
		preload("res://assets/armory/daggers/uncommon.png"),
		preload("res://assets/armory/daggers/rare.png"),
		preload("res://assets/armory/daggers/epic.png"),
		preload("res://assets/armory/daggers/legendary.png"),
	],
	Weapons.SPEAR: [
		preload("res://assets/armory/spear/common.png"),
		preload("res://assets/armory/spear/uncommon.png"),
		preload("res://assets/armory/spear/rare.png"),
		preload("res://assets/armory/spear/epic.png"),
		preload("res://assets/armory/spear/legendary.png"),
	],
	Weapons.RAPIER: [
		preload("res://assets/armory/rapier/common.png"),
		preload("res://assets/armory/rapier/uncommon.png"),
		preload("res://assets/armory/rapier/rare.png"),
		preload("res://assets/armory/rapier/epic.png"),
		preload("res://assets/armory/rapier/legendary.png"),
	],
	Weapons.SCYTHE: [
		preload("res://assets/armory/scythe/common.png"),
		preload("res://assets/armory/scythe/uncommon.png"),
		preload("res://assets/armory/scythe/rare.png"),
		preload("res://assets/armory/scythe/epic.png"),
		preload("res://assets/armory/scythe/legendary.png"),
	],
	Weapons.HALBERD: [
		preload("res://assets/armory/halberd/common.png"),
		preload("res://assets/armory/halberd/uncommon.png"),
		preload("res://assets/armory/halberd/rare.png"),
		preload("res://assets/armory/halberd/epic.png"),
		preload("res://assets/armory/halberd/legendary.png"),
	],
	Weapons.TWIN_AXES: [
		preload("res://assets/armory/twin_axes/common.png"),
		preload("res://assets/armory/twin_axes/uncommon.png"),
		preload("res://assets/armory/twin_axes/rare.png"),
		preload("res://assets/armory/twin_axes/epic.png"),
		preload("res://assets/armory/twin_axes/legendary.png"),
	],
	Weapons.FLAIL: [
		preload("res://assets/armory/flail/common.png"),
		preload("res://assets/armory/flail/uncommon.png"),
		preload("res://assets/armory/flail/rare.png"),
		preload("res://assets/armory/flail/epic.png"),
		preload("res://assets/armory/flail/legendary.png"),
	],
	Weapons.EXECUTIONER: [
		preload("res://assets/armory/executioner/common.png"),
		preload("res://assets/armory/executioner/uncommon.png"),
		preload("res://assets/armory/executioner/rare.png"),
		preload("res://assets/armory/executioner/epic.png"),
		preload("res://assets/armory/executioner/legendary.png"),
	],
	Weapons.LONGSWORD: LONGSWORDS,
	Weapons.GREATSWORD: [
		Armory.WEAPONS[Weapons.GREATSWORD],
		preload("res://assets/armory/greatsword/uncommon.png"),
		preload("res://assets/armory/greatsword/rare.png"),
		preload("res://assets/armory/greatsword/epic.png"),
		preload("res://assets/armory/greatsword/legendary.png"),
	],
	Weapons.AXE: [
		Armory.WEAPONS[Weapons.AXE],
		preload("res://assets/armory/axe/uncommon.png"),
		preload("res://assets/armory/axe/rare.png"),
		preload("res://assets/armory/axe/epic.png"),
		preload("res://assets/armory/axe/legendary.png"),
	],
	Weapons.WARHAMMER: [
		Armory.WEAPONS[Weapons.WARHAMMER],
		preload("res://assets/armory/warhammer/uncommon.png"),
		preload("res://assets/armory/warhammer/rare.png"),
		preload("res://assets/armory/warhammer/epic.png"),
		preload("res://assets/armory/warhammer/legendary.png"),
	],
}
const BLADES := [
	preload("res://assets/arsenal/rapier.png"),
	preload("res://assets/arsenal/scythe.png"),
	preload("res://assets/arsenal/halberd.png"),
	preload("res://assets/arsenal/twin_axes.png"),
	preload("res://assets/arsenal/flail.png"),
	preload("res://assets/arsenal/executioner.png"),
]
const GUARDS := [
	preload("res://assets/arsenal/buckler.png"),
	preload("res://assets/arsenal/heater.png"),
	preload("res://assets/arsenal/tower.png"),
]
# Frame two is the actual hit. Each pose rotates around the same wrist.
const ANGLES := [
	[1.44, 1.52, PI/2, 1.54, 1.65],
	[-.44, .54, 1.36, 1.68, 1.84],
	[.78, 1.28, 1.54, 1.62, 1.72],
	[-.26, .79, 1.48, 1.86, 2.19],
	[-.30, .71, 1.55, 1.84, 2.28],
	[-.45, .46, 1.48, 1.76, 1.95],
]

# Catalog callers without a tier use the original base asset. Equipped items pass 0–4.
static func texture(id: int, tier := -1) -> Texture2D:
	if tier >= 0 and TIERED.has(id):
		return TIERED[id][clampi(tier, 0, TIERED[id].size() - 1)]
	return Armory.WEAPONS[id] if id < 6 else BLADES[id - 6]

static func shield(id: int) -> Texture2D:
	return Armory.SHIELDS[id] if id < 2 else GUARDS[id - 2]

static func draw(canvas: Node2D, id: int, grip: Vector2, angle: float, lag: float, tier := 0) -> void:
	var sprite := texture(id, tier)
	var pivot := Vector2(floorf(sprite.get_width() * .5), sprite.get_height() - 8)
	canvas.draw_set_transform(grip.round(), angle)
	if id == 10:
		# Rotate chain and ball about the ferrule instead of the hand.
		var head := Rect2(0,0,35,34)
		var haft := Rect2(0,34,35,28)
		canvas.draw_texture_rect_region(sprite, Rect2(haft.position - pivot, haft.size), haft)
		var joint := grip + Vector2.UP.rotated(angle) * 20
		canvas.draw_set_transform(joint.round(), angle + lag)
		canvas.draw_texture_rect_region(sprite, Rect2(Vector2(-17,-34), head.size), head)
	else:
		canvas.draw_texture(sprite, -pivot)
	canvas.draw_set_transform(Vector2.ZERO)

# Map the simulation windup to the contact frame even for delayed swings.
static func phase(game: Node, raw: float) -> float:
	if game.weapon < 6 or game.plunging:
		return raw
	var contact := clampf(game.move.x / game.attack_duration, .01, .99)
	if not game.pending_hit:
		return .4 + .6 * maxf(0, (raw - contact) / (1 - contact))
	return minf(.399, raw * .4 / contact)
