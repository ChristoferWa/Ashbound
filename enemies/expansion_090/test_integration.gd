extends SceneTree

const Arena = preload("arena.tscn")
const Registry = preload("registry.gd")
const Save = preload("res://persistence/save_service.gd")
const Ledger = preload("res://statistics/ledger.gd")
var folder := "user://enemy-test-" + Crypto.new().generate_random_bytes(12).hex_encode()
var game
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		failed += 1


func host():
	var arena = Arena.instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	return arena


func run() -> void:
	game = host()
	var service := Save.new(folder)
	root.add_child(service)
	check(service.load_profile(), "isolated save")
	for kind in Registry.ROSTER:
		game.start_run(16 * (1 + kind % 6) + kind - 13)
		check(game.enemies.size() == 1 and game.enemies[0].kind == kind, "campaign spawn")
		var enemy = game.enemies[0]
		var mod_id = enemy.modifier
		var view = game.visuals[0]
		if view.PACK.has(kind):
			check(not view.clips.is_empty() and view.clips.has("death"), "packed clips")
		elif view.CUSTOM.has(kind):
			check(view.Art.texture(view.CUSTOM[kind], view.palette).get_width() > 10, "stamp")
		else:
			check(view.frames.size() >= 4, "GothicVania frames")
		view.advance(enemy, .01)
		for pose in ["idle","move","windup","attack","recovery","hurt","death"]:
			enemy.hurt = 0
			enemy.brain.state = enemy.brain.State.APPROACH
			match pose:
				"move": enemy.x += 5
				"windup": enemy.brain._windup(game, enemy, false)
				"attack": enemy.brain.state = enemy.brain.State.ACTIVE
				"recovery": enemy.brain.state = enemy.brain.State.RECOVER
				"hurt": enemy.hurt = .1
				"death": enemy.hp = 0
			view.advance(enemy, .04)
			check(view.pose == pose, "animation %d %s" % [kind,pose])
			game.queue_redraw()
			await process_frame
		game.start_run(game.campaign.run_seed)
		check(service.begin_run(game), "entry")
		game.free()
		game = host()
		check(service.load_profile() and service.restore_checkpoint(game, service.checkpoint), "restore")
		check(game.enemies[0].kind == kind and game.enemies[0].modifier == mod_id, "same elite")
		var key: String = Registry.Kinds.SPECIES[kind]
		check(service.run_stats.bestiary.has(key), "seen")
		game.enemies[0].hp = 0
		game._simulate(.02)
		Ledger.encounter(service.run_stats, kind, true, true)
		check(service.capture_checkpoint(game), "save clear")
		var serial: int = game.field.run._serial
		check(service.restore_checkpoint(game, service.checkpoint), "restore clear")
		game._simulate(.02)
		check(game.cleared() and game.field.run._serial == serial and serial > 0, "no repeat payout")
		check(service.clear_checkpoint() and service.profile.statistics.bestiary[key] == 1, "lifetime record")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Roster integration failures: ", failed)
	quit(int(failed > 0))
