extends "res://enemies/combatant.gd"

func decide(enemy: Dictionary, distance: float, delta: float) -> void:
	if distance > 43:
		enemy.x += enemy.dir * 55 * delta
	else:
		prepare("Thrust", 0.68, 0.82, 57, 12)
