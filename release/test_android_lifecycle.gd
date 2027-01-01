extends SceneTree

var router = preload("res://release/router.tscn").instantiate()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func back() -> void:
	router.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

func hold(mobile, action: String, index: int) -> void:
	var circle: Vector3 = mobile.layout.circle(action, mobile.area)
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = true
	event.position = Vector2(circle.x, circle.y)
	if action == "joystick":
		event.position.x += 40
	root.push_input(event, true)

func run() -> void:
	root.add_child(router)
	await process_frame
	check(not quit_on_go_back, "Android default quit disabled")
	router._announce("Save notice")
	back()
	check(not router._dialog.visible and not router.exit_prompt.visible, "notice dismissed before exit")
	await process_frame
	var hub = router.current
	hub.hero.x = hub.Hall.STATIONS[4]
	hub.talk()
	hub.select("characters")
	check(hub.active == "characters", "character panel")
	back()
	check(hub.active == "gatekeeper", "nested panel")
	back()
	check(hub.active == "", "station closed")
	back()
	var prompt = router.exit_prompt
	check(prompt.visible and paused, "exit confirmation")
	back()
	check(not prompt.visible and not paused, "back cancels")
	back()
	check(router.exit_prompt == prompt and prompt.visible, "single prompt reused")
	prompt.get_cancel_button().pressed.emit()
	await process_frame
	check(not prompt.visible and not paused and hub.get_node("Mobile").is_processing_input(), "cancel button")
	router.open_training()
	var display = router.current.get_node("Display")
	display.setup()
	back()
	check(not display.modal.visible and not paused, "cancel training setup")
	router.current.return_to_sanctuary()
	await process_frame
	router.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	router.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	router._request_new()
	await process_frame
	var game = router.current
	var mobile = game.get_node("Mobile")
	check(game.playing and router.saves.has_checkpoint(), "start after training")
	back()
	check(paused and mobile.mode == mobile.Mode.MENU, "combat pause")
	game.inventory_ui.open()
	back()
	check(paused and not game.inventory_ui.visible and mobile.get_node("Menu").visible, "inventory to pause")
	mobile.edit()
	back()
	check(paused and mobile.mode == mobile.Mode.MENU, "settings to pause")
	game._open()
	game.archive._confirm()
	back()
	check(game.archive.visible and game.archive.at_home, "cancel abandon")
	back()
	check(paused and not game.archive.visible, "Archivist to pause")
	back()
	check(not paused and game.playing, "resume")
	mobile.compare("weapon", "Current", "Offer", func(): check(false, "Back equipped an item"))
	back()
	check(not paused and not mobile.accept_item.is_valid(), "decline comparison")
	game.field.market.present(game.field.run, game.gear, "test", game.biome, mobile.safe)
	back()
	check(not paused and not game.field.market.visible, "leave merchant")
	for notice in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		hold(mobile, "joystick", 1)
		hold(mobile, "attack", 2)
		hold(mobile, "ability", 3)
		check(mobile.is_held("right") and mobile.is_held("attack") and mobile.is_held("ability"), "held controls")
		game.queued = true
		game.key_guard = true
		var saved: Dictionary = router.saves.checkpoint.duplicate(true)
		router.propagate_notification(notice)
		check(not game.queued and not game.key_guard, "buffered input cleared")
		check(paused and game.fingers.is_empty() and mobile.joystick_axis == 0, "interrupted input")
		router.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		router.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		check(paused and router.saves.checkpoint == saved, "resume retains pause and checkpoint")
		back()
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		root.push_input(drag, true)
		check(not paused and game.fingers.is_empty() and mobile.joystick_finger == -1, "stale drag ignored")
	var room = game.campaign.current
	router.show_refuge()
	router._request_resume()
	await process_frame
	check(router.current.playing and router.current.campaign.current == room and not paused, "continue after suspension")
	router.queue_free()
	await process_frame
	print("Android lifecycle failures: ", int(failed))
	quit(int(failed))
