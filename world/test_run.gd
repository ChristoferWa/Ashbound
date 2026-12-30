extends SceneTree

const Run = preload("res://world/run.gd")
const Catalog = preload("res://rooms/catalog.gd")
var failures := 0
var fastest := 99999
var slowest := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		if failures <= 10:
			push_error(message)

# Mirror 0.5.0 semi-implicit gravity at 60 Hz. Trigger jump two at
# the apex and stop at the first one-way surface crossed on descent.
func landing(room: Dictionary, x: float, y: float) -> float:
	var speed := -270.0
	var second := false
	for frame in 100:
		if speed >= 0 and not second:
			speed = -270
			second = true
		speed += 850.0 / 60
		var previous := y
		y += speed / 60
		if speed >= 0:
			for p in room.platforms:
				if x >= p.position.x and x <= p.end.x and previous <= p.position.y and y >= p.position.y:
					return p.position.y
		if y >= room.ground_y:
			return room.ground_y
	return INF

func geometry(room: Dictionary) -> void:
	var start: Vector2 = room.spawn_points.player
	check(start.x >= 20 and start.y == room.ground_y, room.room_id)
	for door in room.exits:
		check(door.x > room.width - 65 and door.x <= room.width - 20 and door.y == start.y, "exit")
	# Ground is continuous. All upper tiers are nested, so their center
	# can be reached by repeated vertical jumps from the same ground x.
	for p in room.platforms:
		check(p.position.x >= 20 and p.end.x <= room.width - 20 and p.size.x >= 60, "bounds")
		var x: float = p.get_center().x
		var y := start.y
		for attempt in room.platforms.size():
			y = landing(room, x, y)
			if y == p.position.y:
				break
		check(y == p.position.y, "unreachable %s %s" % [room.room_id, p])
	for hazard in room.hazards:
		check(hazard.period - hazard.active_seconds > (hazard.bounds.size.x + 40) / 180.0 + 0.2, "safe crossing")
		check(hazard.bounds.position.x > start.x + 40 and hazard.bounds.end.x < room.exits[0].x - 40, "safe spawn and exit")

func connectivity(run: Run) -> void:
	var reached := {0: true}
	var costs := {}
	for i in run.graph.size():
		var node: Dictionary = run.graph[i]
		var id: int = node.room.biome_id
		check(reached.has(i), "orphan")
		check(node.next.is_empty() == (id == 4 and node.room.encounter_type == "boss"), "dead end")
		for dest in node.next:
			check(dest > i and dest < run.graph.size(), "cycle or invalid link")
			reached[dest] = true
			var target: Dictionary = run.graph[dest].room
			check(target.biome_id == id + int(node.room.encounter_type == "boss"), "boss gate")
	for i in range(run.graph.size() - 1, -1, -1):
		var node: Dictionary = run.graph[i]
		var seconds: int = Run.TIMING[node.room.encounter_type]
		var lower := 0 if node.next.is_empty() else 99999
		var upper := 0
		for dest in node.next:
			lower = mini(lower, costs[dest].x)
			upper = maxi(upper, costs[dest].y)
		costs[i] = Vector2i(seconds + lower, seconds + upper)
	fastest = mini(fastest, costs[0].x)
	slowest = maxi(slowest, costs[0].y)

func progression(run: Run) -> void:
	var events := []
	run.enemies_requested.connect(func(units, biome): events.append([units.size(), biome]))
	run.economy_requested.connect(func(kind, _pos, biome): events.append([kind, biome]))
	check(not run.resolve(0), "unentered room")
	run.enter()
	run.enter()
	var biome := 1
	while not run.finished and run.history.size() <= 24:
		var data := run.room()
		check(run.biome_id() == biome and events.size() == run.history.size(), "dispatch")
		check(events.back() == [data.encounter_type if data.enemies.is_empty() else data.enemies.size(), biome], "encounter")
		check(not run.travel(run.graph.size() - 1) and run.routes().is_empty(), "premature travel")
		check(not run.resolve(run.current - 1) and run.resolve(run.current), "stale resolution")
		check(not run.resolve(run.current) and not run.travel(0), "duplicate or invalid travel")
		if data.encounter_type == "boss":
			biome += 1
		if not run.finished:
			check(run.travel(run.routes().back()), "travel")
	check(biome == 5 and run.finished and run.routes().is_empty(), "completion")

func _initialize() -> void:
	var rooms := {}
	for id in range(1, 5):
		var types := {}
		for room in Catalog.legacy(id):
			check(not rooms.has(room.room_id) and room.biome_id == id, "room ID")
			rooms[room.room_id] = true
			types[room.encounter_type] = true
			geometry(room)
		check(types.has_all(["combat","elite","treasure","merchant","boss"]), "encounter coverage")
	check(rooms.size() >= 20, "catalog size")
	var layouts := {}
	var patterns := {}
	for value in 128:
		var run := Run.new(value, Run.LEGACY)
		randf()
		check(run.graph == Run.new(value, Run.LEGACY).graph, "seed replay")
		layouts[run.graph.map(func(node): return node.room.room_id)] = true
		patterns[run.graph.map(func(node): return node.next)] = true
		connectivity(run)
		progression(run)
	check(layouts.size() > 1 and patterns.size() > 1, "room and topology variation")
	check(fastest >= 1200 and slowest <= 1800, "pacing estimate")
	print("%d rooms, 128 seeds, estimated %d–%d seconds, %d failures" % [rooms.size(), fastest, slowest, failures])
	quit(int(failures > 0))
