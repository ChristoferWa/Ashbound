extends RefCounted

const Synergies = preload("res://builds/synergies.gd")
const INTERVAL := {"fire": 0.5, "poison": 1.0, "bleed": 1.0}
const TICKS := {"fire": 3, "poison": 5, "bleed": 1}
var build := Synergies.new()
var riposte := 0.0
var charged := false
var recovery := 0.0
var chain_cooldown := 0.0


func clear_buffs() -> void:
	build.clear_buffs()
	riposte = 0
	charged = false
	recovery = 0


func on_parry(game) -> void:
	var active = game.gear.active_effects()
	if "riposte" in active:
		riposte = 2
	if "tempest" in active:
		charged = true
	if "sanctuary" in active:
		recovery = 3
	if "counterforce" in active:
		build.timers.counterforce = 2.0
	if "frozen_guard" in active:
		for enemy in Synergies.nearby(game, game.hero.x, 100).slice(0, 3):
			Synergies.chill(enemy)
	if "thunder_guard" in active and build.ready("thunder_guard"):
		build.timers.thunder_guard = 2.0
		for enemy in Synergies.nearby(game, game.hero.x, 100).slice(0, 2):
			_secondary(game, enemy, Synergies.lightning_damage(enemy, 4, active))


func _apply(enemy: Dictionary, key: String, ticks := 0, period := 0.0, spread := false) -> void:
	if not enemy.has("statuses"):
		enemy.statuses = {}
	var interval: float = period if period > 0 else INTERVAL[key]
	var status: Dictionary = enemy.statuses.get(key, {"next": interval, "stacks": 0})
	if spread and status.stacks > 0:
		return
	# Refresh without postponing a tick or shortening a stronger application.
	status.next = minf(status.next, interval)
	status.interval = interval
	status.ticks = maxi(status.get("ticks", 0), ticks if ticks > 0 else TICKS[key])
	status.stacks = mini(3, status.stacks + 1) if key == "bleed" else 1
	status.spread = spread
	enemy.statuses[key] = status


# Secondary deaths still pay out once. They never dispatch hits or more procs.
func _secondary(game, enemy: Dictionary, amount: int) -> void:
	if enemy.hp <= 0:
		return
	enemy.hp -= amount
	if enemy.hp <= 0:
		on_kill(game, enemy, false, false)


func _arcs(game, target: Dictionary, active: Array, damage: int, limit: int) -> void:
	for other in Synergies.nearby(game, target.x, 130, target).slice(0, limit):
		chain_cooldown = 1
		_secondary(game, other, Synergies.lightning_damage(other, damage, active))
		if game.has_method("relic_arc"):
			game.relic_arc(target, other)


func on_hit(game, target: Dictionary, direct_drop_handled := false, first_contact := true) -> void:
	var active = game.gear.active_effects()
	var ember := first_contact and build.ignite(active)
	var discharge := first_contact and build.charge(active)
	if target.hp > 0:
		for key in INTERVAL:
			if key in active:
				_apply(target, key)
		if ember:
			_apply(target, "fire", 4)
		if "toxic_edge" in active:
			_apply(target, "poison", 4, .8)
		if "chilling" in active:
			Synergies.chill(target)
	if "heatwave" in active and target.get("statuses", {}).has("fire") and build.ready("heatwave"):
		for other in Synergies.nearby(game, target.x, 100, target).slice(0, 1):
			build.timers.heatwave = 1.5
			_secondary(game, other, 3)
	if "winters_grasp" in active and target.has("chill") and build.ready("winters_grasp"):
		for other in Synergies.nearby(game, target.x, 100, target).slice(0, 2):
			build.timers.winters_grasp = 3.0
			Synergies.chill(other)
	if discharge and target.hp > 0:
		_secondary(game, target, Synergies.lightning_damage(target, 3, active))
	# Only one arc source per contact, with priority for legendary Tempest.
	if charged:
		charged = false
		_arcs(game, target, active, 8, game.enemies.size())
	elif discharge and "stormbound" in active and build.ready("stormbound"):
		build.timers.stormbound = 2.0
		_arcs(game, target, active, 5, 2)
	elif "lightning" in active and chain_cooldown <= 0:
		_arcs(game, target, active, 4, 1)
	if target.hp <= 0:
		on_kill(game, target, direct_drop_handled)


func on_kill(game, enemy: Dictionary, drop_handled := false, allow_procs := true) -> void:
	if enemy.hp > 0 or enemy.has("summoner") or enemy.get("rewarded", false):
		return
	enemy.rewarded = true
	if not drop_handled:
		preload("res://items/drop_location.gd").spawn(game, enemy)
	if not allow_procs:
		return
	var active = game.gear.active_effects()
	var statuses: Dictionary = enemy.get("statuses", {})
	if "harvest" in active and game.hp > 0 and game.hp < 50:
		game.hp = mini(100, game.hp + 4)
	if statuses.has("poison"):
		if "venom_harvest" in active and game.hp > 0 and game.hp < 70 and build.ready("venom_harvest"):
			game.hp = mini(100, game.hp + 3)
			build.timers.venom_harvest = 6.0
		if "virulent" in active and build.ready("virulent"):
			for other in Synergies.nearby(game, enemy.x, 100):
				if not other.get("statuses", {}).has("poison"):
					_apply(other, "poison", 3, 1.0, true)
					build.timers.virulent = 3.0
					break
	if statuses.has("fire"):
		if "wildfire" in active:
			for other in Synergies.nearby(game, enemy.x, 130):
				_apply(other, "fire", 3, .5, true)
		if "combustion" in active and build.ready("combustion"):
			build.timers.combustion = 2.0
			for other in Synergies.nearby(game, enemy.x, 85).slice(0, 2):
				_secondary(game, other, 5)


func tick_status_effects(game, delta: float) -> void:
	if delta <= 0 or game.hp <= 0:
		return
	build.tick(delta, game.enemies)
	riposte = maxf(0, riposte - delta)
	chain_cooldown = maxf(0, chain_cooldown - delta)
	var before := ceili(recovery)
	recovery = maxf(0, recovery - delta)
	game.hp = mini(100, game.hp + 2 * (before - ceili(recovery)))
	# Resolve deaths after all clocks so newly spread effects start next tick.
	var deaths: Array[Dictionary] = []
	for enemy in game.enemies:
		if enemy.hp <= 0 or not enemy.has("statuses"):
			continue
		for key in enemy.statuses.keys():
			if key not in INTERVAL:
				continue
			var status: Dictionary = enemy.statuses[key]
			status.next -= delta
			while status.next <= 0.000001 and status.ticks > 0:
				status.next += status.get("interval", INTERVAL[key])
				status.ticks -= 1
				enemy.hp -= 3 * status.stacks if key == "bleed" else 2
				if enemy.hp <= 0:
					deaths.append({"enemy": enemy, "spread": status.get("spread", false)})
					break
			if enemy.hp <= 0:
				break
			if status.ticks == 0:
				enemy.statuses.erase(key)
	for death in deaths:
		on_kill(game, death.enemy, false, not death.spread)
