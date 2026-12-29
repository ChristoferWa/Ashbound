extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await process_frame
	var hub = router.current
	hub.hero = Vector2(hub.Hall.STATIONS[4],300)
	hub.talk()
	if hub.active != "gatekeeper":
		push_error("Gatekeeper dialogue failed")
		quit(1)
		return
	hub.select("start")
	await process_frame
	await process_frame
	if router.current == hub or not router.current.get("playing") or paused or not router.saves.has_checkpoint():
		push_error("Gatekeeper departure failed")
		quit(1)
		return
	var game = router.current
	var generation: int = router.saves.store.generation
	for enemy in game.enemies:
		enemy.hp = 0
	game.spawn_drop(game.hero.x)
	game._simulate(0.016)
	if not router.saves.checkpoint.cleared or router.saves.store.generation <= generation or paused:
		push_error("Cleared-room checkpoint failed: " + str(game.archive.notice))
		quit(1)
		return
	var wallet = game.field.run
	var room_id: String = game.campaign.room().room_id
	wallet._drop(room_id, game.hero, "material", 2)
	if not wallet.collect(room_id, game.hero, wallet._serial):
		push_error("Material collection failed")
		quit(1)
		return
	# Exercise the legacy StringName key as well as the actual collection path.
	var ore: int = wallet.materials.get("ore", 0)
	wallet.materials.erase("ore")
	wallet.materials[&"ore"] = ore
	generation = router.saves.store.generation
	game._check_transaction()
	if paused or router.saves.store.generation <= generation or router.saves.checkpoint.economy.materials.get("ore", 0) != ore:
		push_error("Material checkpoint failed: " + str(game.archive.notice))
		quit(1)
		return
	var routes: Array = game.campaign.routes()
	if routes.is_empty():
		push_error("No route after room clear")
		quit(1)
		return
	game._travel(routes[0])
	if router.saves.checkpoint.current != game.campaign.current or paused:
		push_error("Room travel checkpoint failed: " + str(game.archive.notice))
		quit(1)
		return
	router.show_refuge()
	await process_frame
	var resumed_hub = router.current
	resumed_hub.hero = Vector2(resumed_hub.Hall.STATIONS[4],300)
	resumed_hub.talk()
	resumed_hub.select("resume")
	await process_frame
	await process_frame
	if router.current == resumed_hub or not router.current.get("playing") or paused or router.current.field.run.materials.get("ore", 0) != ore:
		push_error("Checkpoint resume failed")
		quit(1)
		return
	print("Gatekeeper departure, room clear, loot, travel and resume passed")
	quit(0)
