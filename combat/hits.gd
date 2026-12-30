extends RefCounted

const Weapons = preload("res://combat/weapons.gd")

static func resolve(game, reach: float, base_damage: int, slam: bool) -> void:
	var behind := 12.0
	if game.equipped == Weapons.RAPIER:
		behind = 0.0
	elif game.equipped == Weapons.SCYTHE:
		behind = 40.0
	for enemy in game.enemies:
		var dx: float = enemy.x - game.hero.x
		var forward: float = dx * game.facing
		if enemy.hp <= 0 or absf(dx) > reach or (not slam and forward < -behind):
			continue
		var floor_y: float = enemy.get("floor_y", game.GROUND)
		var vertical: float = floor_y - game.hero.y
		if (slam and absf(vertical) > 12) or vertical < -35 or vertical > (78 if game.aerial else 58):
			continue
		if game.traversal.blocked(game.hero - Vector2(0, 22), Vector2(enemy.x, floor_y - 22)):
			continue
		var push := signf(dx) if slam else float(game.facing)
		var damage := base_damage
		if not slam and game.equipped == Weapons.HALBERD and forward < 46:
			damage = roundi(base_damage * .60)
		if game.has_method("build_impact"):
			damage = game.build_impact(enemy, damage, slam)
		if game.has_method("relic_impact"):
			damage = game.relic_impact(enemy,damage)
		enemy.hp -= damage
		enemy.hurt = .16 if enemy.kind != 3 else .07
		if not slam and game.equipped == Weapons.RAPIER:
			enemy.hurt *= .40
			push *= .25
		enemy.x = game.traversal.limit_x(Vector2(enemy.x, floor_y), enemy.x + push * (8 if enemy.kind == 3 else 16), 30)
		game.burst(Vector2(enemy.x, floor_y - 30), Color("#f0c77e"))
		game.shake = 5 if damage >= 30 else 3
		game.freeze = .055 if damage >= 30 else .025
		if enemy.hp <= 0:
			game.spawn_drop(enemy.x)
