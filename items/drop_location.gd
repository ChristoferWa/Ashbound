extends RefCounted

# The practice arena and side chambers can suppress drops entirely.
static func spawn(game, enemy: Dictionary) -> void:
	if not game.has_method("reward_point"):
		game.spawn_drop(enemy.x)
		return
	var before: int = game.drops.size()
	game.spawn_drop(enemy.x)
	if game.drops.size() > before:
		var point: Vector2 = game.reward_point(enemy)
		if point.y != game.GROUND:
			game.drops.back()["y"] = point.y
