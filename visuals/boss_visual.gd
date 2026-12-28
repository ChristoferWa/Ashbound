extends "res://visuals/enemy_visual.gd"

func _init() -> void:
	super(3)

func weapon(canvas: Node2D, hand: Vector2, charge: float, strike: float) -> void:
	hand += Vector2(10, 0)
	var blade := hand + Vector2(18 - charge * 19 + strike * 22, -32 - charge * 12 + strike * 44).round()
	canvas.draw_line(hand, blade, Color("985737"), 6)
	canvas.draw_line(hand, blade, Color("edaa69"), 2)
	for side in [-1, 1]:
		canvas.draw_rect(Rect2(blade + Vector2(side * 7 - 6, -8), Vector2(12, 16)), Color("758398"))
		canvas.draw_rect(Rect2(blade + Vector2(side * 12 - 2, -11), Vector2(4, 22)), Color("ffe1ad"))
