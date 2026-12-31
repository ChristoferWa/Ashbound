extends SceneTree

const Hub = preload("res://hub/refuge.tscn")
const Preview = preload("res://hub/preview_service.gd")
var failed := false
var events := []

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true

func touch(index: int, point: Vector2, down := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		root.push_input(event, true)

func exercise() -> void:
	var game = Hub.instantiate()
	var model := Preview.new()
	game.service = model
	# Ignore any local layout overrides during the synthetic input checks.
	game.get_node("Mobile").layout = preload("res://settings/layout.gd").new(
		"user://refuge-test-%d.cfg" % OS.get_process_id())
	game.start_run_requested.connect(func(): events.append("start"))
	game.resume_run_requested.connect(func(): events.append("resume"))
	game.npc_interaction_requested.connect(func(id): events.append(id))
	root.add_child(game)
	await process_frame
	for i in game.IDS.size():
		var resident := game.get_node("Hall/" + game.IDS[i]) as AnimatedSprite2D
		check(resident != null and resident.is_playing(), "animated resident " + game.IDS[i])
		if resident:
			check(resident.position == Vector2(game.Hall.STATIONS[i], 300), "station alignment")
			check(resident.sprite_frames.get_frame_count(&"default") == 8, "eight idle poses")
	var gateway = game.get_node("Hall/Gateway")
	var arch := gateway.get_node("Arch") as Sprite2D
	check(arch.texture.get_size() == Vector2(1152, 768), "Pixor sheet dimensions")
	check(arch.hframes == 12 and arch.vframes == 8, "gateway grid")
	var mobile = game.get_node("Mobile")
	var panel = game.get_node("Interface/Panel")
	var list = panel.get_node("Body/Scroll/List")
	check(game.nearby_npc() == "blacksmith" and game.service == model, "entry and injection")
	game.hurt_player(100)
	game.perform("attack")
	check(game.hp == 100 and game.attack_time == 0, "sanctuary safety")
	var joy: Vector3 = mobile.layout.circle("joystick", mobile.area)
	var talk: Vector3 = mobile.layout.circle("interact", mobile.area)
	var point := Vector2(talk.x,talk.y)
	touch(1, Vector2(joy.x+joy.z/2,joy.y))
	check(game.fingers.values().has("right"), "joystick")
	touch(2, point)
	await process_frame
	await process_frame
	check(panel.visible and game.fingers.is_empty() and not mobile.visible, "modal capture")
	game.perform("jump")
	check(game.jumps == 0 and not mobile.is_processing_input(), "panel isolation")
	click(list.get_child(0))
	await process_frame
	check(model.ash == 235 and game.get_node("Hall").decor.forge == 1, "GUI purchase")
	game.select("axe")
	game.select("shield")
	check(model.ash == 200 and model.unlocked.size() == 2, "no double spend")
	click(panel.get_node("Body/Top/Close"))
	check(not panel.visible and mobile.is_processing_input(), "resume controls")
	game.perform("jump")
	game._physics_process(1.0/60)
	check(game.hero.y < 300 and game.velocity.y < 0, "campaign jump")
	mobile.pause_game()
	mobile.edit()
	check(paused and mobile.mode == mobile.Mode.EDIT, "shared layout editor")
	mobile._switch(mobile.Mode.PLAY) # Leave without saving test defaults.
	game.hero = Vector2(245,300)
	game.velocity = Vector2.ZERO
	check(mobile.hit(point) == "" and game.nearby_npc() == "", "outside range")
	mobile.layout.entries.interact.center = Vector2(0.65, 0.4)
	game.hero.x = 349
	var moved: Vector3 = mobile.layout.circle("interact", mobile.area)
	check(mobile.hit(Vector2(moved.x,moved.y)) == "interact" and mobile.hit(point) == "", "custom hitbox")
	game.fingers[0] = "right"
	for i in 300:
		game._physics_process(1.0/60)
	check(game.camera_x == game.WIDTH - roundf(game.camera.view_size().x) and game.room == 0 and game.hero.x == 1100, "camera and exit guard")
	mobile.clear_input()
	for i in range(1,5):
		game.hero = Vector2(game.Hall.STATIONS[i],300)
		game.talk()
		await process_frame
		check(game.active == game.IDS[i] and panel.visible, "NPC %d" % i)
		match i:
			1:
				game.select("flask")
				game.select("flask")
				game.select("flask")
				check(model.flask == 3 and model.ash == 110, "flask cap")
			2:
				game.select("ember")
				game.select("ember")
				check(model.equipped == "ember", "equip relic")
				game.select("veil")
				game.select("veil")
				check(model.equipped == "veil" and model.ash == 20, "swap relic")
			3:
				for key in ["equipment", "bestiary", "statistics"]:
					game.select(key)
					check(list.get_child_count() >= 4 and model.page == key, "archive " + key)
					game.select("back")
				game.select("bestiary")
				var safe := Rect2(48,20,530,294)
				panel.fit(safe)
				await process_frame
				check(safe.encloses(panel.get_global_rect()), "inset panel")
			4:
				check(list.get_child_count() == 2, "continue available")
				gateway.flare = 0.0
				game.select("start")
				check(gateway.flare > 0.0, "departure flare")
				game.select("resume")
		game.close_panel()
	check(events == ["blacksmith","alchemist","relic_keeper","archivist","gatekeeper","start","resume"], "signals")
	model.has_save = false
	game.talk()
	game.select("resume")
	check(list.get_child_count() == 1 and events.back() == "gatekeeper", "no saved run")
	check(Preview.new().unlocked.is_empty(), "session-only purchases")
	game.free()
	print("Ashen Refuge tests ", "FAILED" if failed else "passed")
	quit(int(failed))
