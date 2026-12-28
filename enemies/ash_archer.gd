extends "res://enemies/combatant.gd"

var retreat := 0.45

func decide(enemy: Dictionary, distance: float, delta: float) -> void:
	if distance > 245:
		enemy.x += enemy.dir * 46 * delta
	elif distance < 130 and retreat > 0:
		enemy.x -= enemy.dir * 85 * delta
		retreat -= delta
	else:
		retreat = 0.45
		# The host advances arrows and resolves their damage.
		prepare("Arrow", 1.05, 0.95, 640, 0)
