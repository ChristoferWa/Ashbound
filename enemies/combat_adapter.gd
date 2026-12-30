extends "res://main.gd"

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
		var step := delta
		if has_method("relic_enemy_speed"):
			step *= float(call("relic_enemy_speed",enemy))
		if enemy.has("chill") and enemy.brain.state == enemy.brain.State.APPROACH:
			var slow := .90 if enemy.kind in [3, 6, 9, 12] else .80
			step = minf(step, delta * slow)
		var before: float = enemy.x
		enemy.brain.tick(self, enemy, step)
		traversal.move_enemy(enemy, before, delta, platforms)
		if hp <= 0:
			break

func _draw() -> void:
	super._draw()
	for enemy in enemies:
		var ai = enemy.brain
		if enemy.kind > 3 or enemy.hp <= 0 or ai.state != ai.State.WINDUP:
			continue
		var floor_y: float = enemy.get("floor_y", GROUND)
		var origin := Vector2(enemy.x - camera_x, floor_y - (30 if enemy.kind == 1 else 3))
		var lane := Vector2(enemy.dir * (ai.reach + ai.travel), 0)
		var progress: float = 1.0 - ai.remaining / ai.anticipation
		draw_line(origin, origin + lane, Color("a13c36"), 4)
		draw_line(origin, origin + lane * progress, Color("ffdb83"), 4)
		var label: String = ai.attack
		if enemy.kind == 3:
			label = "P%d  %s" % [ai.phase, label]
		draw_string(font, Vector2(clampf(origin.x - 56, 4, 516), floor_y - 104),
			label, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color("ffdb83"))
