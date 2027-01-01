extends RefCounted

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

const Weapons = preload("res://combat/weapons.gd")

static func resolve(game, reach: float, base_damage: int, slam: bool, height := 58.0) -> void:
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
		var feet := EnemyKinds.feet(enemy, game.GROUND)
		var feet_y := feet.y
		# Species 4-12 hop in place above floor_y. They stay hittable from that
		# floor as before, and now also at the height where they are drawn.
		if not enemy.has("y"):
			var base: float = enemy.get("floor_y", game.GROUND)
			if absf(game.hero.y - base) < absf(game.hero.y - feet_y):
				feet_y = base
		if absf(game.hero.y - feet_y) > (35.0 if slam else height):
			continue
		var boss := EnemyKinds.is_boss(enemy.kind)
		var floor_y: float = feet_y
		var vertical: float = floor_y - game.hero.y
		if (slam and absf(vertical) > 12) or vertical < -35 or vertical > (78 if game.aerial else 58):
			continue
		if game.traversal.blocked(game.hero - Vector2(0, 22), Vector2(enemy.x, floor_y - 22)):
			continue
		var push := signf(dx) if slam else float(game.facing)
		var damage := base_damage
		if not slam and game.equipped == Weapons.HALBERD and forward < 46:
			damage = roundi(base_damage * .60)
		if EnemyKinds.ordinary(enemy.kind):
			damage = enemy.brain.mitigate(game, enemy, damage, slam)
		var expansion: bool = preload("res://bosses/expansion_090/classification.gd").IDS.has(enemy.kind)
		if enemy.kind == 41 and enemy.brain.state == enemy.brain.State.RECOVER:
			damage = roundi(damage * 1.25)
		if expansion:
			push = 0
		if game.has_method("build_impact"):
			damage = game.build_impact(enemy, damage, slam)
		if game.has_method("relic_impact"):
			damage = game.relic_impact(enemy,damage)
		enemy.hp -= damage
		enemy.hurt = .16 if not boss else .07
		if not slam and game.equipped == Weapons.RAPIER:
			enemy.hurt *= .40
			push *= .25
		enemy.x = game.traversal.limit_x(Vector2(enemy.x, floor_y), enemy.x + push * (8 if boss else 16), 30)
		game.burst(Vector2(enemy.x, feet.y - 30), Color("#f0c77e"))
		game.shake = 5 if damage >= 30 else 3
		game.freeze = .055 if damage >= 30 else .025
		if enemy.hp <= 0 and not enemy.has("summoner"):
			preload("res://items/drop_location.gd").spawn(game, enemy)
