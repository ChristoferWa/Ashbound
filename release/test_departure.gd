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
	if router.current == resumed_hub or not router.current.get("playing") or paused:
		push_error("Checkpoint resume failed")
		quit(1)
		return
	print("Gatekeeper departure, room clear, loot, travel and resume passed")
	quit(0)
