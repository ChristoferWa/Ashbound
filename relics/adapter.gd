extends RefCounted

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

# Stable IDs survive JSON and keep delayed poison out of subsequent rooms.
static func index_room(room_id: String, enemies: Array) -> Dictionary:
	var by_id := {}
	for i in enemies.size():
		by_id[room_id + "/" + str(i)] = enemies[i]
	return by_id

static func impact(by_id: Dictionary, id: String, hp: int) -> Dictionary:
	var enemy: Dictionary = by_id[id]
	return {"source": "direct", "target": id, "hp": hp, "melee": true,
		"burning": enemy.get("statuses", {}).has("fire"), "elite": enemy.get("elite", false),
<<<<<<< 14
======= 2
		"boss": EnemyKinds.is_boss(enemy.kind)}
======= 3
		"boss": preload("res://bosses/expansion_090/classification.gd").is_boss(enemy.kind)}
>>>>>>>

# Call after the existing equipment effects. The arc ID must come from an
# actual chain, never just from the presence of a lightning affix.
static func connected(by_id: Dictionary, impact_context: Dictionary, damage: int, arc_id := "") -> Dictionary:
	var c := impact_context.duplicate()
	var enemy: Dictionary = by_id[c.target]
	c.damage = damage
	c.alive = enemy.hp > 0
	c.poisoned = enemy.get("statuses", {}).has("poison")
	if by_id.has(arc_id) and by_id[arc_id].hp > 0:
		c.arc = arc_id
	if c.poisoned:
		for id in by_id:
			var other: Dictionary = by_id[id]
			if id == c.target or other.hp <= 0:
				continue
			var distance := absf(other.x - enemy.x)
			if distance <= 100 and distance < c.get("distance", INF):
				c.distance = distance
				c.nearby = id
	return c

# Terminal sink only. Never dispatch combat, statuses, drops or death hooks.
static func apply_secondary(by_id: Dictionary, events: Array) -> void:
	for event in events:
		if event.get("source") != "relic" or not event.get("secondary", false):
			continue
		var enemy: Dictionary = by_id.get(event.target, {})
		if enemy.get("hp", 0) > 1:
			enemy.hp = maxi(1, enemy.hp - clampi(event.damage, 0, 6))
