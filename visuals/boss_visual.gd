extends "res://visuals/enemy_visual.gd"

func _init() -> void:
	super(3)

func weapon(canvas: Node2D, hand: Vector2, charge: float, strike: float, tint: Color) -> void:
	Armory.draw(canvas, 4, hand, 0.48 - charge * 0.86 + strike * 1.29, 1.4, facing, tint)
