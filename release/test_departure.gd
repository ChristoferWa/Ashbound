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
	print("Gatekeeper departure passed")
	quit(0)
