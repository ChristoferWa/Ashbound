extends RefCounted

const Weapons = preload("res://combat/weapons.gd")

static func resolve(game, reach: float, base_damage: int, slam: bool) -> void:
	var damage: int = base_damage
	for enemy in game.enemies:
		var dx: float = enemy.x - game.hero.x
		if enemy.hp <= 0 or absf(dx) > reach or (not slam and dx * game.facing < -12):
			continue
		var push := signf(dx) if slam else float(game.facing)
		enemy.hp -= damage
		enemy.hurt = .16 if enemy.kind != 3 else .07
		enemy.x = clampf(enemy.x + push * (8 if enemy.kind == 3 else 16), 30, game.WIDTH - 30)
		game.burst(Vector2(enemy.x, game.GROUND - 30), Color("#f0c77e"))
		game.shake = 5 if damage >= 30 else 3
		game.freeze = .055 if damage >= 30 else .025
		if enemy.hp <= 0:
			game.spawn_drop(enemy.x)
