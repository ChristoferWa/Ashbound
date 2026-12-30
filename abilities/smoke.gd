extends SceneTree

# Use a disposable user directory. The release router owns its normal save path.
const Catalog = preload("catalog.gd")
const Runtime = preload("controller.gd")
const Registry = preload("res://enemies/expansion/registry.gd")

func _initialize() -> void:
	exercise.call_deferred()

func frame(label: String) -> void:
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if "--capture" in OS.get_cmdline_user_args():
			root.get_texture().get_image().save_png("user://%s.png" % label)

func exercise() -> void:
	var router = preload("res://release/router.tscn").instantiate()
	root.add_child(router)
	await process_frame
	if router.saves.has_checkpoint():
		push_error("Use an empty, disposable user directory for this test")
		quit(1)
		return
	router.saves.profile.statistics.enemies_defeated = 50
	if not router.saves.select_character("shade"):
		push_error("Shade unlock failed")
		quit(1)
		return
	var hub = router.current
	hub.refresh()
	hub.hero.x = hub.Hall.STATIONS[4]
	hub.talk()
	hub.select("cycle_ability")
	await frame("picker")
	hub.select("start")
	await process_frame
	await process_frame
	var game = router.current
	if game == hub or game.ability.selected != "venom_burst" or not game.use_ability():
		push_error("Loadout handoff failed")
		quit(1)
		return
	router.show_refuge()
	await process_frame
	hub = router.current
	hub.hero.x = hub.Hall.STATIONS[4]
	hub.talk()
	hub.select("resume")
	await process_frame
	await process_frame
	game = router.current
	if game == hub or game.ability.selected != "venom_burst" or game.use_ability():
		push_error("Hub resume lost cooldown")
		quit(1)
		return
	game.set_physics_process(false)
	game.hero = Vector2(260,300)
	game.facing = 1
	game.enemies.clear()
	game.visuals.clear()
	for x in [309,350,409]:
		Registry.spawn(game,x,0)
	for owner in Catalog.LOADOUTS:
		for id in Catalog.LOADOUTS[owner]:
			var a := Runtime.new()
			a.select(owner,id)
			a.begin()
			game.ability = a
			game.hero.x = 260
			for enemy in game.enemies:
				enemy.hp = enemy.max_hp
			if not a.activate(game):
				push_error("Cannot activate " + id)
				quit(1)
				return
			a.update(game,0.17)
			game.player_visual.sync_from_game(game)
			game.queue_redraw()
			await frame(id)
			if id == "crushing_strike":
				a.update(game,0.36)
				await frame("crush_impact")
	print("Gatekeeper selection, hub resume and twelve ability smoke checks passed")
	quit()
