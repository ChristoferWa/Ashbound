extends RefCounted

const Kinds = preload("kinds.gd")
const Brain = preload("brain.gd")
const Visual = preload("visual.gd")
const MODIFIERS := ["armored", "swift", "empowered", "regenerating", "volatile", "relentless"]
# Role, primary move, health, approach speed, engagement distance, tell,
# damage, horizontal half-width, recovery, supported spawn surfaces.
const WALK := ["floor", "ledge"]
const FLY := ["air", "floor", "ledge"]
const HEAVY := ["floor"]
const ROSTER := {
	13: ["guard", "Icebreaker", 80, 46, 66, .96, 17, 38, 1.10, WALK],
	14: ["ranged", "Frost bolt", 43, 60, 315, .78, 10, 7, 1.12, WALK],
	15: ["skirmisher", "Echo", 44, 100, 156, .86, 12, 32, .94, FLY],
	16: ["heavy", "Fault", 108, 32, 90, 1.12, 19, 96, 1.42, HEAVY],
	17: ["skirmisher", "Pounce", 46, 123, 178, .72, 12, 27, .93, WALK],
	18: ["melee", "Cinders", 50, 67, 45, .64, 9, 26, .86, WALK],
	19: ["caster", "Fire pit", 42, 50, 270, 1.00, 12, 39, 1.25, WALK],
	20: ["heavy", "Anvil", 94, 44, 85, 1.06, 21, 49, 1.36, HEAVY],
	21: ["guard", "Riposte", 72, 62, 64, .79, 14, 36, 1.03, WALK],
	22: ["skirmisher", "Plunge", 57, 91, 174, .92, 15, 36, 1.12, FLY],
	23: ["caster", "Anathema", 45, 55, 264, .93, 11, 24, 1.20, WALK],
	24: ["melee", "Flurry", 56, 103, 47, .65, 9, 29, 1.23, WALK],
	25: ["skirmisher", "Phase cut", 55, 96, 156, .88, 14, 30, 1.12, FLY],
	26: ["ranged", "Rift orb", 44, 70, 290, .88, 12, 10, 1.05, FLY],
	27: ["guard", "Lance", 91, 40, 119, .97, 17, 64, 1.26, HEAVY],
	28: ["caster", "Rupture", 78, 45, 227, 1.15, 16, 40, 1.45, HEAVY],
}


static func query(biome, role := "", surface := "") -> Array[int]:
	var result: Array[int] = []
	var id := Kinds.biome_id(biome)
	for kind in ROSTER:
		var row: Array = ROSTER[kind]
		if 5 + (kind - 13) / 4 != id:
			continue
		if (role.is_empty() or role == row[0]) and (surface.is_empty() or surface in row[9]):
			result.append(kind)
	return result


static func spec(kind: int, depth := 0) -> Dictionary:
	if not ROSTER.has(kind):
		return {}
	var row: Array = ROSTER[kind]
	var pressure := clampf(depth / 24.0, 0, 1)
	return {"id": Kinds.SPECIES[kind], "role": row[0], "move": row[1], "hp": row[2],
		"speed": row[3] * (1.0 + .12 * pressure), "range": row[4], "warning": row[5],
		"damage": row[6] + roundi(2 * pressure), "radius": row[7],
		"recovery": row[8] * (1.0 - .08 * pressure), "surfaces": row[9].duplicate()}


# Each socket is {position: Vector2, surface: String, role?: String}.
# A local stream keeps encounter construction independent of loot and particles.
static func encounter(biome, sockets: Array, seed_value: int, depth: int, elite := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var backline := false
	var used := []
	for socket in sockets:
		if result.size() >= (3 if depth >= 8 else 2):
			break
		if not socket is Dictionary or not socket.get("position") is Vector2 or not socket.position.is_finite():
			continue
		if result.any(func(unit): return unit.position == socket.position):
			continue
		var surface: String = socket.get("surface", "floor")
		var options := query(biome, socket.get("role", ""), surface)
		for kind in options.duplicate():
			if backline and ROSTER[kind][0] in ["ranged", "caster"]:
				options.erase(kind)
		if options.is_empty():
			continue
		var fresh := options.filter(func(k): return k not in used)
		if not fresh.is_empty():
			options.assign(fresh)
		var kind: int = options[rng.randi_range(0, options.size() - 1)]
		used.append(kind)
		backline = backline or ROSTER[kind][0] in ["ranged", "caster"]
		var modifier: String = MODIFIERS[rng.randi_range(0, 5)] if elite and result.is_empty() else ""
		result.append({"kind": kind, "archetype": Kinds.SPECIES[kind], "position": socket.position,
			"surface": surface, "rank": "elite" if modifier != "" else "normal",
			"modifier": modifier, "depth": depth})
	return result


static func spawn(game, kind: int, point: Vector2, surface := "floor", depth := 0, modifier := "") -> Dictionary:
	if not ROSTER.has(kind) or surface not in ROSTER[kind][9] or not point.is_finite():
		return {}
	if modifier != "" and modifier not in MODIFIERS:
		return {}
	var feet := point
	feet.x = clampf(feet.x, 30, game.WIDTH - 30)
	if surface == "floor":
		feet.y = game.GROUND
	elif surface == "ledge":
		var supported := false
		for rect in game.platforms:
			if absf(rect.position.y - feet.y) <= 2 and feet.x >= rect.position.x and feet.x <= rect.end.x:
				feet.y = rect.position.y
				supported = true
				break
		if not supported:
			return {}
	else:
		feet.y = clampf(feet.y, 65, game.GROUND - 18)
	var info := spec(kind, depth)
	var ai := Brain.new(info)
	ai.lift = game.GROUND - feet.y
	var enemy := {"kind": kind, "x": feet.x, "y": feet.y, "hp": info.hp, "max_hp": info.hp,
		"hurt": 0.0, "timer": 0.0, "dir": -1.0, "brain": ai,
		"elite": not modifier.is_empty(), "modifier": modifier}
	game.enemies.append(enemy)
	game.visuals.append(Visual.new(kind))
	return enemy


static func spawn_unit(game, unit: Dictionary, depth: int) -> Dictionary:
	if not unit.get("position") is Vector2 or unit.has("modifiers"):
		return {}
	var kind: int = unit.get("kind", Kinds.SPECIES.find(unit.get("archetype", "")))
	var modifier: String = unit.get("modifier", "")
	if modifier == "" and unit.get("rank") == "elite":
		modifier = MODIFIERS[posmod(depth + kind, MODIFIERS.size())]
	return spawn(game, kind, unit.position, unit.get("surface", "floor"), unit.get("depth", depth), modifier)
