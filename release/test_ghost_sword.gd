extends SceneTree

class Router extends "res://release/router.gd":
	func _ready() -> void:
		saves = Save.new("user://rig-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		saves.progression = account
		saves.relics = relics
		add_child(saves)
		adapter = Adapter.new(account, relics, saves)
		adapter.available = saves.load_profile()
		show_refuge()

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func active(game, label: String) -> void:
	var rig = game.player_visual
	rig.sync_from_game(game)
	check(rig.get_child_count() == 1 and not rig.has_node("Facing/Carry")
		and rig.get_node("Facing/WeaponVisual") == rig.weapon_visual
		and rig.weapon_visual.is_visible_in_tree(), label)

func run() -> void:
	var router = Router.new()
	root.add_child(router)
	active(router.current, "Sanctuary")
	router._open_campaign(false)
	var first = router.current.player_visual
	active(router.current, "departure")
	router.show_refuge()
	await process_frame
	check(not is_instance_valid(first), "released campaign")
	active(router.current, "return")
	router.open_training()
	var training = router.current.player_visual
	for path in ["Facing/WeaponVisual", "Facing/Carry"]:
		var pose = training.get_node(path)
		check(pose.get_child_count() == 1 and pose.get_child(0).pose == pose, "training accent")
	router.show_refuge()
	await process_frame
	check(not is_instance_valid(training), "released training")
	router._open_campaign(true)
	var game = router.current
	active(game, "continue")
	game.hp = 0
	game._simulate(0.016)
	game.player_visual.sync_from_game(game)
	check(not game.player_visual.weapon_visual.is_visible_in_tree(), "death")
	router.show_refuge()
	router._open_campaign(false)
	active(router.current, "next run")
	await process_frame
	check(not is_instance_valid(game), "released dead actor")
	router.free()
	print("Ghost sword lifecycle failures: ", failures)
	quit(int(failures > 0))
