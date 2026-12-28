extends "res://enemies/combatant.gd"

func decide(enemy: Dictionary, distance: float, delta: float) -> void:
	if distance > 110:
		enemy.x += enemy.dir * 118 * delta
	else:
		prepare("Pounce", 0.54, 0.91, 29, 13, 88.0, 400.0)
