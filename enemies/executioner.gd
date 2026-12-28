extends "res://enemies/combatant.gd"

var last := ""

func decide(enemy: Dictionary, distance: float, delta: float) -> void:
	if enemy.hp * 2 <= enemy.max_hp:
		phase = 2
	if distance > 250 or (distance > 110 and last == "Charge"):
		enemy.x += enemy.dir * (86 if phase == 2 else 65) * delta
		return
	if distance > 110:
		prepare("Charge", 0.95, 1.25, 34, 18, 220.0, 420.0)
	elif phase == 2 and last != "Sweep":
		prepare("Sweep", 0.78, 1.1, 120, 16)
	elif distance <= 72:
		prepare("Overhead smash", 1.08, 1.45, 80, 22)
	else:
		enemy.x += enemy.dir * 72 * delta
		return
	last = attack
