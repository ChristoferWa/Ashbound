extends RefCounted

# Simulation seconds. Equipment changes clear benefits but never refund a cooldown.
var timers := {}
var embers := 0
var charges := 0


func ready(key: String) -> bool:
	return timers.get(key, 0.0) <= 0


func clear_buffs() -> void:
	embers = 0
	charges = 0
	for key in ["momentum", "counterforce", "charge", "ember"]:
		timers.erase(key)


func tick(delta: float, enemies: Array) -> void:
	for key in timers.keys():
		timers[key] -= delta
		if timers[key] <= 0:
			timers.erase(key)
	if ready("charge"):
		charges = 0
	if ready("ember"):
		embers = 0
	for enemy in enemies:
		for key in ["chill", "shocked", "shatter_lock"]:
			if enemy.has(key):
				enemy[key] -= delta
				if enemy[key] <= 0:
					enemy.erase(key)


func dodge(active: Array) -> void:
	if "momentum" in active and ready("dodge_lock"):
		timers.momentum = 1.5
		timers.dodge_lock = 3.0


func speed_factor() -> float:
	return 1.0 if ready("momentum") else 1.08


# Called on confirmed contacts before statuses from this swing are applied.
func impact(active: Array, target: Dictionary, damage: int, hp: int, slam: bool) -> int:
	var bonus := 0.0
	var statuses: Dictionary = target.get("statuses", {})
	if "scorching" in active and statuses.has("fire"):
		bonus += .08
	if "corrosion" in active and statuses.has("poison"):
		bonus += .07
	if "executioners_edge" in active and target.hp <= target.max_hp * .3:
		bonus += .12
	if "bloodsteel" in active and hp <= 25:
		bonus += .10
	if "shatter" in active and target.has("chill") and not target.has("shatter_lock"):
		bonus += .15
		target.erase("chill")
		target.shatter_lock = 2.5
	var flat := 0
	if not slam and not ready("counterforce") and "counterforce" in active:
		flat = 5
		timers.erase("counterforce")
	return roundi(damage * (1.0 + minf(.20, bonus))) + flat


func charge(active: Array) -> bool:
	if "static_charge" not in active:
		return false
	timers.charge = 3.0
	charges += 1
	if charges < 3:
		return false
	charges = 0
	return true


func ignite(active: Array) -> bool:
	if "ember_strike" not in active:
		return false
	timers.ember = 4.0
	embers += 1
	if embers < 3:
		return false
	embers = 0
	return true


static func nearby(game, origin: float, radius: float, exclude: Dictionary = {}) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for enemy in game.enemies:
		if enemy.hp > 0 and not is_same(enemy, exclude) and absf(enemy.x - origin) <= radius:
			targets.append(enemy)
	targets.sort_custom(func(a, b): return absf(a.x - origin) < absf(b.x - origin))
	return targets


static func chill(enemy: Dictionary) -> void:
	if not enemy.has("shatter_lock"):
		enemy.chill = 1.5


static func lightning_damage(enemy: Dictionary, amount: int, active: Array) -> int:
	if "conductive" in active and enemy.has("shocked"):
		amount += 2
	enemy.shocked = 3.0
	return amount
