extends RefCounted

# Status clocks belong to the target, player buffs to this run.
const INTERVAL := {"fire": 0.5, "poison": 1.0, "bleed": 1.0}
const TICKS := {"fire": 3, "poison": 5, "bleed": 1}
var riposte := 0.0
var charged := false
var recovery := 0.0
var chain_cooldown := 0.0


func clear_buffs() -> void:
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


func _apply(enemy: Dictionary, key: String) -> void:
	if not enemy.has("statuses"):
		enemy.statuses = {}
	var status: Dictionary = enemy.statuses.get(key, {"next": INTERVAL[key], "stacks": 0})
	status.ticks = TICKS[key]
	status.stacks = mini(3, status.stacks + 1) if key == "bleed" else 1
	enemy.statuses[key] = status


func on_hit(game, target: Dictionary, direct_drop_handled := false) -> void:
	var active = game.gear.active_effects()
	for key in INTERVAL:
		if key in active and target.hp > 0:
			_apply(target, key)
	if charged or ("lightning" in active and chain_cooldown <= 0):
		var storm := charged
		charged = false
		for other in game.enemies:
			if is_same(other, target) or other.hp <= 0 or absf(other.x - target.x) > 130:
				continue
			chain_cooldown = 1
			other.hp -= 8 if storm else 4
			if game.has_method("relic_arc"):
				game.relic_arc(target,other)
			if other.hp <= 0:
				on_kill(game, other)
			if not storm:
				break
	if target.hp <= 0:
		on_kill(game, target, direct_drop_handled)


func on_kill(game, enemy: Dictionary, drop_handled := false) -> void:
	if enemy.hp > 0 or enemy.get("rewarded", false):
		return
	enemy.rewarded = true
	var active = game.gear.active_effects()
	if "harvest" in active and game.hp > 0 and game.hp < 50:
		game.hp = mini(100, game.hp + 4)
	if "wildfire" in active and enemy.get("statuses", {}).has("fire"):
		for other in game.enemies:
			if other.hp > 0 and absf(other.x - enemy.x) <= 130:
				_apply(other, "fire")
	if not drop_handled:
		game.spawn_drop(enemy.x)


func tick_status_effects(game, delta: float) -> void:
	if delta <= 0 or game.hp <= 0:
		return
	riposte = maxf(0, riposte - delta)
	chain_cooldown = maxf(0, chain_cooldown - delta)
	var before := ceili(recovery)
	recovery = maxf(0, recovery - delta)
	game.hp = mini(100, game.hp + 2 * (before - ceili(recovery)))
	# Resolve deaths after all clocks so newly spread fire starts next tick.
	var deaths: Array[Dictionary] = []
	for enemy in game.enemies:
		if enemy.hp <= 0 or not enemy.has("statuses"):
			continue
		for key in enemy.statuses.keys():
			var status: Dictionary = enemy.statuses[key]
			status.next -= delta
			while status.next <= 0.000001 and status.ticks > 0:
				status.next += INTERVAL[key]
				status.ticks -= 1
				enemy.hp -= 3 * status.stacks if key == "bleed" else 2
				if enemy.hp <= 0:
					deaths.append(enemy)
					break
			if enemy.hp <= 0:
				break
			if status.ticks == 0:
				enemy.statuses.erase(key)
	for enemy in deaths:
		on_kill(game, enemy)
