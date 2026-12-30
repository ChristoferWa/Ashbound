extends "res://world/test_run.gd"

const Checkpoint = preload("res://persistence/checkpoint.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Loot = preload("res://items/loot.gd")
const Account = preload("res://progression/service.gd")
const Hooks = preload("res://progression/run_hooks.gd")
const SEEDS := 1000

func _initialize() -> void:
	exercise.call_deferred()

func exercise() -> void:
	var layouts := {}
	var templates := {}
	for id in range(1, 9):
		var kinds := {}
		for room in Catalog.biome(id):
			geometry(room)
			check(not templates.has(room.room_id), "duplicate template")
			check(not layouts.has(room.platforms), "duplicate geometry")
			templates[room.room_id] = true
			layouts[room.platforms] = true
			kinds[room.encounter_type] = true
			check(room.biome_id == id and room.biome_key == Catalog.KEYS[id - 1], "identity")
			check((room.progression_depth == 4) == (Loot.tier_for(room.progression_depth, 9999) == 4), "legendary gate")
			for unit in room.enemies:
				check(unit.position.x > 180 and unit.position.x < 1040, "spawn clearance")
		check(kinds.has_all(Run.TIMING.keys()), "encounter variety")
	check(templates.size() >= 100, "template count")
	var seen := {}
	var paths := {}
	for value in SEEDS:
		var world := Run.new(value)
		randf()
		check(world.graph == Run.new(value).graph, "seed replay %d" % value)
		_graph(world, seen)
		paths[_complete(world, value)] = true
	check(paths.size() == 16, "all route combinations")
	check(seen.size() == templates.size(), "every template generated")
	check(fastest >= 1800 and slowest <= 2700, "pacing estimate")
	_restore()
	print("Expanded: %d seeds, %d layouts, %d paths, %d–%d seconds, %d failures" %
		[SEEDS, layouts.size(), paths.size(), fastest, slowest, failures])
	quit(int(failures > 0))

func _graph(world: Run, seen: Dictionary) -> void:
	var reached := {0:true}
	var ids := {}
	var seeds := {}
	var costs := {}
	for i in world.graph.size():
		var node: Dictionary = world.graph[i]
		var data: Dictionary = node.room
		check(reached.has(i), "orphan")
		check(not ids.has(data.room_id) and not seeds.has(data.room_seed), "duplicate reward or RNG key")
		ids[data.room_id] = true
		seeds[data.room_seed] = true
		seen[data.room_id] = true
		var boss: bool = data.encounter_type == "boss"
		check(node.next.is_empty() == (boss and data.progression_depth == 4), "premature termination")
		check(node.next.size() <= 2, "mobile choices")
		for dest in node.next:
			check(dest > i and dest < world.graph.size(), "forward links")
			var target: Dictionary = world.graph[dest].room
			check(target.progression_depth == data.progression_depth + int(boss), "depth transition")
			check(i == 0 or boss or data.biome_id == target.biome_id, "unexpected biome crossing")
			reached[dest] = true
	for i in range(world.graph.size() - 1, -1, -1):
		var node: Dictionary = world.graph[i]
		var seconds: int = Run.TIMING[node.room.encounter_type]
		var low := 0 if node.next.is_empty() else 99999
		var high := 0
		for dest in node.next:
			low = mini(low, costs[dest].x)
			high = maxi(high, costs[dest].y)
		costs[i] = Vector2i(seconds + low, seconds + high)
	fastest = mini(fastest, costs[0].x)
	slowest = maxi(slowest, costs[0].y)

func _complete(world: Run, mask: int) -> Array:
	var bosses := []
	world.enter()
	while not world.finished and world.history.size() < 40:
		var previous := world.current
		check(world.routes().is_empty() and not world.travel(previous), "unresolved travel")
		var boss: bool = world.room().encounter_type == "boss"
		if boss:
			bosses.append(world.biome_id())
		check(world.resolve(previous) and not world.resolve(previous), "resolve once")
		if world.finished:
			break
		var options := world.destinations()
		var index := (mask >> bosses.size()) & 1 if previous == 0 or boss else mask % options.size()
		check(not world.travel(0) and not world.travel(-1), "reject revisit")
		check(world.travel(options[index].node) and not world.resolve(previous), "stale resolution")
	check(world.finished and bosses.size() == 4 and world.routes().is_empty(), "victory")
	return bosses

func _restore() -> void:
	# Captured from main 6fb6cdc before changing world generation (Godot 4.5.1).
	var golden := {0:3484615923, 601:2396938846, 9223372036854775789:763273560}
	for seed_value in golden:
		var legacy := Run.new(seed_value, Run.LEGACY)
		check(hash(var_to_bytes(Checkpoint._route(legacy))) == golden[seed_value], "legacy route fixture")
	for version in [Run.LEGACY, Run.EXPANDED]:
		var host = preload("res://main.tscn").instantiate()
		root.add_child(host)
		host.set_physics_process(false)
		host.start_world(Run.new(601, version))
		var world: Run = host.campaign
		var account := Account.new()
		var hooks := Hooks.new(account, world, "route-check")
		while world.room().encounter_type != "boss":
			world.resolve(world.current)
			world.travel(world.routes().back())
		host.load_room()
		check(host.reward_depth() == 1 and host.field._biome == 1, "early economy")
		check(host.biome == (5 if version == Run.EXPANDED else 1), "chosen region")
		for enemy in host.enemies:
			enemy.hp = 0
		world.resolve(world.current)
		var balance := account.balance()
		check(balance >= 15, "credited first stage")
		var wallet = host.field.run
		wallet.gold = 81
		wallet.materials["ore"] = 7
		wallet.defeat(world.room().room_id, "0", 1, host.hero)
		var serial: int = wallet._serial
		var data := Checkpoint.capture(host, "route-check", Ledger.fresh(), {"token":7})
		if version == Run.LEGACY:
			data.erase("world_version")
			data.erase("progression_depth")
		var bad := data.duplicate(true)
		bad.rng[2] = "invalid"
		check(Checkpoint.prepare(bad).is_empty(), "invalid selection RNG")
		bad = data.duplicate(true)
		bad.world_version = 999
		check(Checkpoint.prepare(bad).is_empty(), "unknown version")
		bad = data.duplicate(true)
		bad.progression_depth = 4
		check(Checkpoint.prepare(bad).is_empty(), "false depth")
		bad = data.duplicate(true)
		bad.route[0][1].clear()
		check(Checkpoint.prepare(bad).is_empty(), "modified exits")
		var prepared := Checkpoint.prepare(bytes_to_var(var_to_bytes(data)))
		check(not prepared.is_empty(), "restore " + Checkpoint.validation_error)
		Checkpoint.apply(host, data, prepared)
		var resumed: Run = host.campaign
		check(world.graph == resumed.graph and world.history == resumed.history and resumed.routes() == world.routes(), "exact snapshot")
		check(world._rng.state == resumed._rng.state and resumed.world_version == version, "generator state")
		hooks = Hooks.new(account, resumed, "route-check")
		check(hooks != null and account.balance() == balance and not resumed.resolve(resumed.current), "restored boss receipt")
		host.field.run.defeat(resumed.room().room_id, "0", 1, host.hero)
		check(host.field.run._serial == serial and host.field.run.gold == 81 and host.field.run.materials.ore == 7, "wallet replay")
		check(resumed.travel(resumed.routes().back()) and not resumed.travel(world.current), "no return farming")
		host.free()
