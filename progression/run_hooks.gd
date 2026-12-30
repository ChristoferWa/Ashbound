extends RefCounted

const Service = preload("res://progression/service.gd")
const World = preload("res://world/run.gd")

var _account: Service
var _world: World
var _run_id: String

# Keep one instance alive for the lifetime of a run. Binding after a checkpoint
# load also reconciles a resolved room whose reward callback was interrupted.
func _init(account: Service, world: World, run_id: String) -> void:
	_account = account
	_world = world
	_run_id = run_id
	_world.routes_changed.connect(_resolved)
	_world.completed.connect(_resolved)
	_resolved()

func _resolved() -> void:
	if not _world.resolved:
		return
	var room := _world.room()
	match room.encounter_type:
		"boss":
			_account.on_boss_killed(_run_id, _world.progression_depth())
			_account.on_biome_cleared(_run_id, _world.progression_depth())
		"elite":
			_account.on_elite_killed(_run_id, _world.progression_depth())
	if _world.finished:
		_account.on_run_completed(_run_id)
