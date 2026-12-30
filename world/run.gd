extends RefCounted

const Catalog = preload("res://rooms/catalog.gd")
const TIMING := {"combat": 65, "elite": 90, "treasure": 25, "merchant": 45, "boss": 120}

signal room_entered(room: Dictionary)
signal enemies_requested(units: Array, biome_id: int)
signal economy_requested(kind: String, position: Vector2, biome_id: int)
signal routes_changed
signal completed

var exploration := {}
var run_seed: int
var graph := []
var history := []
var current := 0
var resolved := false
var finished := false
var _entered := -1
var _rng := RandomNumberGenerator.new()

func _init(value: int) -> void:
	run_seed = value
	_rng.seed = value
	var previous := -1
	for biome in range(1, 5):
		previous = _build_biome(biome, previous)
	history.append(current)

func _add(room: Dictionary, depth: int) -> int:
	graph.append({"room": room, "depth": depth, "next": []})
	return graph.size() - 1

func _draw(pool: Array) -> Dictionary:
	return pool.pop_at(_rng.randi_range(0, pool.size() - 1))

func _build_biome(id: int, previous: int) -> int:
	var fights := []
	var special := {}
	for room in Catalog.biome(id):
		if room.encounter_type == "combat":
			fights.append(room)
		else:
			special[room.encounter_type] = room
	var entry := _add(_draw(fights), 0)
	if previous >= 0:
		graph[previous].next.append(entry)

	# Alternate the order of the risk and supply forks. Each lane has a
	# guaranteed successor and one lane can cross to the other destination.
	var risk := [special.elite, _draw(fights)]
	var supply := [special.treasure, special.merchant]
	var forks := [risk, supply] if _rng.randi_range(0, 1) else [supply, risk]
	var first := [_add(_draw(forks[0]), 1), _add(_draw(forks[0]), 1)]
	var second := [_add(_draw(forks[1]), 2), _add(_draw(forks[1]), 2)]
	graph[entry].next = first
	var cross := _rng.randi_range(0, 1)
	for lane in 2:
		graph[first[lane]].next.append(second[lane])
	graph[first[cross]].next.append(second[1 - cross])

	var approach := _add(_draw(fights), 3)
	for node in second:
		graph[node].next.append(approach)
	var detour := _add(_draw(fights), 4)
	var boss := _add(special.boss, 5)
	graph[approach].next.append(detour)
	if _rng.randi_range(0, 1):
		graph[approach].next.append(boss)
	graph[detour].next.append(boss)
	return boss

func room() -> Dictionary:
	return graph[current].room.duplicate(true)

func biome_id() -> int:
	return graph[current].room.biome_id

func routes() -> Array:
	if not resolved or finished:
		return []
	return graph[current].next.duplicate()

# Connect consumers first. Enter subsequent rooms only through travel().
func enter() -> void:
	if _entered == current:
		return
	_entered = current
	var data := room()
	room_entered.emit(data.duplicate(true))
	if not data.enemies.is_empty():
		enemies_requested.emit(data.enemies, biome_id())
	else:
		economy_requested.emit(data.encounter_type, data.spawn_points.interaction, biome_id())
	routes_changed.emit()

func resolve(node_id: int) -> bool:
	if _entered != current or node_id != current or finished or resolved:
		return false
	resolved = true
	if graph[current].next.is_empty():
		finished = true
		completed.emit()
	routes_changed.emit()
	return true

func travel(destination: int) -> bool:
	if destination not in routes():
		return false
	current = destination
	history.append(current)
	resolved = false
	enter()
	return true
