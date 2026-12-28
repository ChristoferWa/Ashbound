extends "res://main.gd"

const EnemyVisual = preload("res://visuals/enemy_visual.gd")
const BossVisual = preload("res://visuals/boss_visual.gd")

var visuals: Array[EnemyVisual] = []
var drawing_world := false
var roster: Array[Dictionary] = []

func load_room() -> void:
	super.load_room()
	visuals.clear()
	for enemy in enemies:
		visuals.append(BossVisual.new() if enemy.kind == 3 else EnemyVisual.new(enemy.kind))

func _physics_process(delta: float) -> void:
	var paused := freeze > 0 or hp <= 0 or won
	super._physics_process(delta)
	for i in enemies.size():
		if not paused or enemies[i].hp <= 0:
			visuals[i].advance(enemies[i], delta)

func _draw() -> void:
	# Hide the legacy body loop only during synchronous parent drawing.
	roster = enemies
	enemies = []
	drawing_world = true
	super._draw()
	enemies = roster
	drawing_world = false

func cleared() -> bool:
	# The parent's exit check is the last draw hook before touch controls.
	if drawing_world:
		enemies = roster
		drawing_world = false
		for i in enemies.size():
			visuals[i].paint(self, enemies[i], Vector2(enemies[i].x - camera_x, GROUND))
	return super.cleared()
