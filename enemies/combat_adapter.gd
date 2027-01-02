extends "res://main.gd"

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

const BossKinds = preload("res://bosses/expansion_090/classification.gd")
const BRAINS := [
	preload("res://enemies/hollow_guard.gd"),
	preload("res://enemies/ash_archer.gd"),
	preload("res://enemies/ash_stalker.gd"),
	preload("res://enemies/executioner.gd"),
]

func spawn(x: float, kind: int) -> void:
	super.spawn(x, kind)
	var enemy: Dictionary = enemies.back()
	enemy.brain = BRAINS[kind].new()
	enemy.max_hp = [58, 39, 45, 220][kind]
	enemy.hp = enemy.max_hp

func _simulate(delta: float) -> void:
	if freeze > 0 or hp <= 0 or won:
		super._simulate(delta)
		return
	super._simulate(delta)
	if hp <= 0 or won:
		return
	for enemy in enemies:
		if enemy.has("summoner") and enemies[enemy.summoner].hp <= 0:
			enemy.hp = 0
			continue
		var step := delta
		if has_method("relic_enemy_speed"):
			step *= float(call("relic_enemy_speed",enemy))
		if enemy.has("chill") and enemy.brain.state == enemy.brain.State.APPROACH:
			var slow := .90 if BossKinds.is_boss(enemy.kind) else .80
			step = minf(step, delta * slow)
		if BossKinds.IDS.has(enemy.kind):
			step = clampf(step, delta*.80, delta)
		var before: float = enemy.x
		enemy.brain.tick(self, enemy, step)
		traversal.move_enemy(enemy, before, delta, platforms)
		if hp <= 0:
			break

	# Materialize attendants only after iteration. Keep indices stable for relics.
	for i in enemies.size():
		var owner_enemy := enemies[i]
		if owner_enemy.erase("call_guard") and owner_enemy.hp > 0:
			spawn(clampf(owner_enemy.x-owner_enemy.dir*65,30,WIDTH-30),0)
			visuals.append(EnemyVisual.new(0))
			var guard := enemies.back() as Dictionary
			guard.summoner = i
			guard.hp = 24
			guard.max_hp = 24

func _draw() -> void:
	super._draw()
	for enemy in enemies:
		var ai = enemy.brain
		if enemy.kind > 3 or enemy.hp <= 0 or ai.state != ai.State.WINDUP:
			continue
		var floor_y: float = enemy.get("floor_y", GROUND)
		var origin := Vector2(enemy.x - camera_x, floor_y - (30 if enemy.kind == 1 else 3))
		var lane := Vector2(enemy.dir * (ai.reach + ai.travel), 0)
		# Timing lives above the attacker. Keep the shot path and melee extent static.
		if enemy.kind == 1:
			for distance in range(26, int(absf(lane.x)), 64):
				var tip := origin + Vector2(enemy.dir * distance, 0)
				var tail := tip - Vector2(enemy.dir * 4, 0)
				var arrow := PackedVector2Array([tail - Vector2(0, 3), tip, tail + Vector2(0, 3)])
				draw_polyline(arrow, Color("231725"), 3)
				draw_polyline(arrow, Color("ffdb83"), 1)
		else:
			draw_dashed_line(origin, origin + lane, Color("ff925c"), 2, 5)
			draw_line(origin + lane, origin + lane - Vector2(0, 6), Color("ffdb83"), 2)
		var label: String = ai.attack
		if enemy.kind == 3:
			if has_node("HUD"):
				continue
			label = "P%d  %s" % [ai.phase, label]
		var point := Vector2(clampf(origin.x - 56, 4, camera.view_size().x - 124), floor_y - 104)
		draw_string_outline(font, point, label, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Color("100e20"))
		draw_string(font, point,
			label, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color("ffdb83"))
