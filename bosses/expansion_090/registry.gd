extends RefCounted

const Kinds = preload("classification.gd")
const Brain = preload("brain.gd")
const Portrait = preload("portrait.gd")
# Biome, health, approach speed, accent, opening rotation, second rotation.
const TABLE := {
	40:[5,280,84,"87ebff",["Great axe","Ice spires","Rime bolts"],["Ice spires","Great axe","Rime bolts","Great axe"]],
	41:[6,310,65,"ff883d",["Crater","Lava vents","Sweep"],["Lava vents","Sweep","Crater","Lava vents"]],
	42:[7,265,90,"f89fdf",["Vespers","Ritual","Anathema"],["Crozier","Vespers","Ritual","Crozier","Anathema"]],
	43:[8,320,105,"b29aff",["Shift","Void lance","Eclipse"],["Shift","Void lance","Eclipse","Nightfall"]],
	44:[5,138,99,"56ccff",["Pike","Ice spires"],[]],
	45:[6,152,138,"ff6242",["Pounce","Crater"],[]],
	46:[7,165,83,"ffe18b",["Bash","Anathema","Pike"],[]],
	47:[8,158,115,"dc78ff",["Shift","Bite","Nightfall"],[]],
}

static func spawn(game, x: float, kind: int, depth := 0) -> Dictionary:
	if not TABLE.has(kind):
		return {}
	var row: Array = TABLE[kind]
	var level := clampi(depth if depth > 0 else row[0]-4, 1, 4)
	var health := int(row[1]) + clampi(level - (row[0]-4), -2, 2) * 8
	var enemy := {kind=kind, x=clampf(x,60,game.WIDTH-60), dir=-1.0, timer=0.0, hurt=0.0,
		hp=health, max_hp=health, elite=Kinds.is_miniboss(kind), depth=level,
		brain=Brain.new(row, level)}
	game.enemies.append(enemy)
	game.visuals.append(Portrait.new(kind, Color(row[3])))
	return enemy

# Called by the persistent campaign only. The profile stores claims by run and room.
static func reward(service, run_id: String, room: String, enemy: Dictionary) -> bool:
	if not service or enemy.hp > 0 or not TABLE.has(enemy.kind):
		return false
	if Kinds.is_major(enemy.kind):
		var paid: bool = service.on_boss_killed(run_id,enemy.depth)
		var cleared: bool = service.on_biome_cleared(run_id,enemy.depth)
		return paid or cleared
	return service.grant_reward(run_id,"miniboss/"+room,3+enemy.depth)

# Consume the selected template without changing the route or its saved identity.
static func room_kind(data: Dictionary) -> int:
	if data.enemies.is_empty():
		return -1
	var explicit: int = data.enemies[0].get("kind",-1)
	if TABLE.has(explicit):
		return explicit
	if data.biome_id in range(5,9):
		if data.encounter_type == "boss":
			return 40 + data.biome_id - 5
		if data.encounter_type == "challenge":
			return 44 + data.biome_id - 5
	return -1
