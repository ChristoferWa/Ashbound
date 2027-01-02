extends RefCounted

const WEAPONS := [
	preload("res://assets/armory/greatsword/common.png"),
	preload("res://assets/armory/longsword/common.png"),
	preload("res://assets/armory/knife.png"),
	preload("res://assets/armory/spear.png"),
	preload("res://assets/armory/warhammer/common.png"),
	preload("res://assets/armory/axe/common.png"),
	preload("res://assets/armory/rust.png"),
]
const BOWS := [
	preload("res://assets/armory/bow0.png"),
	preload("res://assets/armory/bow1.png"),
	preload("res://assets/armory/bow2.png"),
]
const SHIELDS := [preload("res://assets/armory/round.png"), preload("res://assets/armory/kite.png")]

# Positive angles sweep clockwise from upright. Mirror the whole pose, including the grip.
static func draw(canvas: Node2D, id: int, grip: Vector2, angle: float, scale: float = 1.0,
		side: float = 1.0, tint: Color = Color.WHITE) -> void:
	var sprite: Texture2D = WEAPONS[id]
	var pose := Transform2D(angle, Vector2.ZERO).scaled(Vector2(side, 1) * scale)
	pose.origin = grip.round()
	canvas.draw_set_transform_matrix(pose)
	canvas.draw_texture(sprite, Vector2(-10, 8 - sprite.get_height()), tint)
	canvas.draw_set_transform(Vector2.ZERO)
