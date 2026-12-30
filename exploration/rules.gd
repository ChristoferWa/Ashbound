extends RefCounted

const Rewards = preload("res://encounters/rewards.gd")
const Loot = preload("res://items/loot.gd")
const NAMES = ["Survival", "Precision", "Agility", "the Elite", "Endurance", "the Relic", "Cache"]
const HINTS = ["Strike the cracked stone", "Walk through the light", "Jump to the high seal", "Press the floor switch"]
const TASKS = ["Survive three waves", "Dodge and parry the pair • +6 gold unhurt",
	"Land on four seals while blue • red resets", "Danger! Defeat a double-health elite",
	"Four waves • no flask", "Touch three runes in order under fire • then win", "Open the hidden chest"]
const WAVES = [3, 1, 4, 1, 4, 3, 1]
const BIOMES = {"frozen_bastion":5, "ember_depths":6, "forsaken_cathedral":7, "hollow_realm":8}

static func register(seed_value: int, node: int, room_id: String, biome, depth: int) -> Dictionary:
	var region = BIOMES.get(biome, biome)
	if not region is int or region < 1 or region > 8 or depth < 1:
		return {}
	var id := "secret/%d/%s" % [node, room_id]
	var rng := Rewards.stream(seed_value, id)
	return {id=id, seed=seed_value, depth=depth, kind=rng.randi_range(0,6),
		clue=rng.randi_range(0,3), x=rng.randi_range(520,890)}

static func describe(world, index: int) -> Dictionary:
	var room: Dictionary = world.graph[index].room
	if room.encounter_type != "combat":
		return {}
	# Expanded acts have a mandatory entry fight at column zero, unlike the
	# shared gatehouse and optional vertical/secret rooms at column three.
	if world.world_version == world.EXPANDED:
		var depth: int = room.get("progression_depth", 1)
		if not room.get("exploration_site", world.graph[index].depth == 0):
			return {}
		return register(world.run_seed, index, room.room_id, room.biome_id, depth)
	var depth := 1
	var previous = world.graph[0].room.biome_id
	for step in world.history:
		var region = world.graph[step].room.biome_id
		if region != previous:
			depth += 1
			previous = region
		if step == index:
			break
	# Stable main has mandatory combat nodes at local depths zero and three.
	# Pick one per stage, independent of skipped side routes.
	var placement := Rewards.stream(world.run_seed, "passage/%d" % depth)
	var chosen := 0 if placement.randi_range(0,1) == 0 else 3
	if not room.get("exploration_site",world.graph[index].depth == chosen):
		return {}
	return register(world.run_seed, index, room.room_id, room.biome_id, depth)

static func discovered(site: Dictionary, feet: Vector2, striking: bool) -> bool:
	var distance := absf(feet.x - site.x)
	match site.clue:
		0: return striking and distance < 58 and feet.y >= 250
		1: return distance < 13
		2: return distance < 42 and feet.y <= 240
		3: return distance < 19 and feet.y == 300
	return false

static func reward(site: Dictionary, flawless: bool, progression := {}) -> Dictionary:
	var rng := Rewards.stream(site.seed, "reward/" + site.id)
	var k: int = site.kind
	var gold: int = [14,10,7,17,20,10,4][k] + rng.randi_range(0,2)
	if k == 1 and flawless:
		gold += 6
	var item = null
	if k in [3,4] and rng.randf() < 0.25:
		item = Loot.new(rng.randi(), progression).roll(clampi(site.depth,1,4))
	return {gold=gold, ward=k == 5, item=item}

static func valid(world, states, cleared: bool) -> bool:
	if not states is Dictionary:
		return false
	var allowed := {}
	for index in world.history:
		var site := describe(world, index)
		if site.is_empty() or (index == world.current and not cleared):
			continue
		allowed[site.id] = true
	for id in states:
		if not allowed.has(id) or states[id] not in ["found","spent","claimed"]:
			return false
	return true

# Advance the run receipt and profile claim in the same store generation.
static func advance(old: Dictionary, next: Dictionary, claims: Dictionary, run_id: String, current: Dictionary) -> bool:
	for id in old:
		if not next.has(id):
			return false
	for id in next:
		var prior = old.get(id, "")
		if prior == next[id]:
			continue
		if current.get("id") != id or {"":"found","found":"spent","spent":"claimed"}.get(prior) != next[id]:
			return false
		if next[id] == "claimed":
			var key: String = run_id + "/" + id
			if claims.has(key):
				return false
			claims[key] = true
	return true
