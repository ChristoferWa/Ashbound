extends RefCounted

const Ability = preload("res://abilities/controller.gd")
const Items = preload("items.gd")
const Economy = preload("economy.gd")
const World = preload("res://world/run.gd")
const Pack = preload("res://inventory/pack.gd")
const Ledger = preload("res://statistics/ledger.gd")


static func _route(world: World) -> Array:
	var result := []
	for node in world.graph:
		result.append([node.room.room_id, node.next.duplicate()])
	return result


static func capture(host, run_id: String, stats: Dictionary, temporary: Dictionary) -> Dictionary:
	var world: World = host.campaign
	var codec := Items.new()
	var data := {"run_id": run_id, "time": int(Time.get_unix_time_from_system()),
		"world_version": world.world_version, "progression_depth": world.progression_depth(),
		"exploration": world.exploration.duplicate(),
		"seed": world.run_seed, "history": world.history.duplicate(), "route": _route(world),
		"current": world.current, "room": world.room().room_id, "biome": world.biome_id(),
		"hp": host.hp, "stats": stats.duplicate(true), "relics": temporary.duplicate(true),
		"weapon": codec.encode(host.gear.current(0)), "shield": codec.encode(host.gear.current(1)),
		"inventory": [], "rng": [host.loot._rng.state, host.loot._affix_rng.state, host.loot._selection.state],
		"cleared": host.cleared(), "drops": []}
	for item in host.gear.carried():
		data.inventory.append(codec.encode(item))
	for drop in host.drops:
		var row := {"x": float(drop.x), "item": codec.encode(drop.item)}
		if drop.has("y"):
			row.y = float(drop.y)
		data.drops.append(row)
	if host.get("ability") and host.ability.locked:
		data.ability = host.ability.serialize()
	data.economy = Economy.capture(host.field.run, codec)
	return data


# Build everything off-tree. No live run is touched until all validation succeeds.
static var validation_error := ""

# Godot raises a script error when it compares some mixed types with ==.
static func _same(a, b) -> bool:
	return typeof(a) == typeof(b) and var_to_bytes(a) == var_to_bytes(b)

static func prepare(data) -> Dictionary:
	validation_error = ""
	if not data is Dictionary or not data.get("run_id") is String or data.run_id.is_empty():
		validation_error = "run identity"
		return {}
	if data.has("ability") and not Ability.valid_state(data.ability):
		validation_error = "ability"
		return {}
	for key in ["seed", "time", "current", "biome", "hp"]:
		if not data.get(key) is int:
			validation_error = "numeric fields"
			return {}
	if data.hp <= 0 or data.time < 0 or not data.get("cleared") is bool:
		validation_error = "health or cleared flag"
		return {}
	for key in ["history", "inventory", "rng", "drops", "route"]:
		if not data.get(key) is Array:
			validation_error = "array fields"
			return {}
	if not Ledger.valid(data.get("stats")) or not data.get("relics") is Dictionary:
		validation_error = "statistics or relics"
		return {}
	if data.rng.size() not in [2,3] or not data.rng.all(func(value): return value is int):
		validation_error = "random state"
		return {}
	# Missing generation metadata means the immutable 0.8.0 generator.
	var version = data.get("world_version", World.LEGACY)
	if not version is int or version not in [World.LEGACY, World.EXPANDED]:
		validation_error = "world version"
		return {}
	var world := World.new(data.seed, version)
	if not _same(data.route, _route(world)) or data.history.any(func(node): return not node is int) or data.history.is_empty() or data.history[0] != 0:
		validation_error = "route or history"
		return {}
	world.enter()
	for node in data.history.slice(1):
		if not node is int or not world.resolve(world.current) or not world.travel(node):
			validation_error = "route transition"
			return {}
	if data.current != world.current or data.biome != world.biome_id() or not _same(data.get("room"), world.room().room_id):
		validation_error = "current room"
		return {}
	if version == World.EXPANDED or data.has("progression_depth"):
		if not data.get("progression_depth") is int or data.progression_depth != world.progression_depth():
			validation_error = "progression depth"
			return {}
	if not preload("res://exploration/rules.gd").valid(world, data.get("exploration", {}), data.cleared):
		validation_error = "exploration"
		return {}
	var codec := Items.new()
	var pack := Pack.new()
	for slot in 2:
		var item := codec.decode(data.get(["weapon", "shield"][slot]))
		if not item or item.slot != slot:
			validation_error = "equipped item"
			return {}
		pack.equip(item)
	for row in data.inventory:
		if not pack.collect(codec.decode(row)):
			validation_error = "inventory item"
			return {}
	var drops: Array[Dictionary] = []
	for row in data.drops:
		if not row is Dictionary or not row.get("x") is float or not is_finite(row.x):
			validation_error = "drop position"
			return {}
		var item := codec.decode(row.get("item"))
		if not item:
			validation_error = "drop item"
			return {}
		drops.append({"x": row.x, "item": item, "rarity": item.rarity,
			"weapon": maxi(0, host_weapon_index(item))})
		# Older checkpoints only recorded x and always drew gear on the floor.
		if row.has("y"):
			if not row.y is float or not is_finite(row.y):
				validation_error = "drop height"
				return {}
			drops.back()["y"] = row.y
	var economy := Economy.restore(data.get("economy"), data.seed, codec)
	if not economy:
		validation_error = "economy: " + Economy.validation_error
		return {}
	return {"world": world, "pack": pack, "economy": economy, "drops": drops}


static func host_weapon_index(item) -> int:
	for i in Items.Loot.catalog.size() - 1:
		if Items.Loot.catalog[i].visual_id == item.visual_id:
			return i
	return -1


# False if the host did not mount the whole world. Then the host may be half
# changed and must be discarded or started over, as the release router does.
# Nothing outside the host has changed. An error in the middle of start_world
# shows as a missing last step. Other script errors are not visible here.
static func apply(host, data: Dictionary, prepared: Dictionary) -> bool:
	# Mount the validated graph, including exploration receipts.
	var world: World = prepared.world
	world.exploration = data.get("exploration", {}).duplicate()
	host.start_world(world)
	if host.campaign != world or world._entered != world.current or host.field._room != world.room().room_id:
		return false
	if host.get("ability"):
		host.ability = Ability.new()
		host.ability.restore(data.get("ability", {"character":"vanguard", "id":"shield_bash", "cooldown":0, "buff":0}))
	host.field.run = prepared.economy
	host.gear = prepared.pack
	host.gear.changed.connect(host._equipped)
	for slot in 2:
		host._equipped(slot, host.gear.current(slot))
	host.hp = data.hp
	host.drops.assign(prepared.drops)
	host.loot._rng.state = data.rng[0]
	host.loot._affix_rng.state = data.rng[1]
	if data.rng.size() == 3:
		host.loot._selection.state = data.rng[2]
	if data.cleared:
		for i in host.enemies.size():
			host.enemies[i].hp = 0
			host.enemies[i].restored = true
			host.dead[i] = true
		world.resolve(world.current)
	return true
