extends SceneTree

# Camera rules: bounds, zoom, conversions, tracking, transitions, vertical
# rooms and screen-space HUD. tests/camera/alignment.gd checks drawn pixels.

const Rig = preload("res://camera/rig.gd")
const World = preload("res://world/run.gd")
const STEP := 1.0 / 60
const ASPECTS := {"16:9": Vector2i(640, 360), "19.5:9": Vector2i(780, 360), "20:9": Vector2i(800, 360)}
var checks := 0
var failures := 0


class Host extends Node2D:
	var hero := Vector2(560, 300)
	var velocity := Vector2.ZERO
	var facing := 1


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.01


func run() -> void:
	_zoom()
	_conversions()
	_tracking()
	_vertical()
	await _layouts()
	await _rooms()
	await _scenes()
	print("Camera checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


func _host(area := Rect2(0, 0, 1120, 480), size := Vector2(640, 360)) -> Array:
	var port := SubViewport.new()
	port.size = size
	root.add_child(port)
	var host := Host.new()
	port.add_child(host)
	var rig := Rig.new()
	rig.enter(host, area)
	return [host, rig, port]


func _move(host: Host, rig: Rig, velocity: Vector2, steps: int) -> void:
	host.velocity = velocity
	if velocity.x:
		host.facing = signi(int(velocity.x))
	for i in steps:
		host.hero += velocity * STEP
		rig.track(host, STEP)


func _zoom() -> void:
	var made := _host()
	var rig: Rig = made[1]
	var gain := rig.view_size().x * rig.view_size().y / (640.0 * 360.0)
	check(gain >= 1.10 and gain <= 1.20, "visible area grows 10 to 20 percent, got %.3f" % gain)
	check(made[0].scale.x == made[0].scale.y and is_equal_approx(made[0].scale.x, rig.zoom), "proportions")
	made[2].free()
	made = _host(Rect2(0, 0, 640, 360))
	check(made[1].zoom == 1 and made[0].position == Vector2.ZERO, "a one-screen room keeps its scale")
	made[2].free()
	made = _host(Rect2(0, 0, 640, 360), Vector2(800, 360))
	check(made[1].zoom == 1 and made[0].position == Vector2.ZERO, "a narrow room starts at the left edge")
	made[2].free()


func _conversions() -> void:
	for size in ASPECTS.values():
		for area in [Rect2(0, 0, 1120, 480), Rect2(0, -224, 1120, 704), Rect2(0, 0, 640, 360)]:
			var made := _host(area, size)
			var host: Host = made[0]
			var rig: Rig = made[1]
			host.hero = Vector2(700, area.position.y + 200)
			for i in 40:
				rig.track(host, STEP)
			for point in [Vector2.ZERO, Vector2(37.5, 291), Vector2(1120, -100), host.hero]:
				var screen := rig.world_to_screen(point)
				check(near(rig.screen_to_world(screen), point), "round trip")
				# What drawing code does: subtract camera x, let the root do the rest.
				check(near(host.get_global_transform() * (point - Vector2(rig.position.x, 0)), screen), "drawing agrees with conversion")
				check(near(host.get_global_transform() * (rig.screen_space() * screen), screen), "screen space drawing")
			check(near(rig.world_to_screen(rig.position), Vector2(host.position.x, 0)), "view corner")
			check(near(rig.view_rect().position, rig.position) and near(rig.view_rect().size * rig.zoom, Vector2(size)), "view rect")
			made[2].free()


func _tracking() -> void:
	var made := _host()
	var host: Host = made[0]
	var rig: Rig = made[1]
	var middle := rig.view_size().x / 2
	check(rig.position.x == roundf(560 + Rig.LOOKAHEAD - middle), "enters framed on the hero, looking ahead")
	# Dead zone: small steps and turning on the spot leave the view alone.
	var held := rig.position
	for i in 6:
		_move(host, rig, Vector2(60 * (1 if i % 2 == 0 else -1), 0) * 0.5, 10)
	host.facing = -1
	_move(host, rig, Vector2.ZERO, 30)
	check(rig.position == held, "fidgeting and turning do not move the view")
	# Jump: the floor stays put.
	host.velocity.y = -270
	while true:
		host.velocity.y += 850 * STEP
		host.hero.y = minf(300, host.hero.y + host.velocity.y * STEP)
		if host.hero.y == 300:
			host.velocity.y = 0
		rig.track(host, STEP)
		check(rig.position.y == held.y, "a floor jump does not scroll")
		if host.velocity.y == 0:
			break
	# Running, reversing and dodging: no backwards motion, no jumps, no lag.
	host.hero.x = 400
	host.facing = 1
	rig.cut(host)
	var last := rig.position.x
	var step := 0.0
	for speed in [180, 180, 350, 180]:
		for i in 12:
			_move(host, rig, Vector2(speed, 0), 1)
			check(rig.position.x >= last, "no jitter while running")
			step = maxf(step, rig.position.x - last)
			last = rig.position.x
	check(step <= 9, "eased motion, largest step %.1f" % step)
	check(rig.world_to_screen(host.hero).x < 640 * 0.62, "hero never outruns the view")
	host.hero.x = 700
	rig.cut(host)
	var before := rig.position.x
	_move(host, rig, Vector2(-180, 0), 1)
	check(absf(rig.position.x - before) <= 4, "reversing does not snap")
	_move(host, rig, Vector2(-180, 0), 60)
	check(rig.world_to_screen(host.hero).x > 320, "looks ahead to the left")
	# Frame rate independence.
	var ends := []
	for rate in [30, 60, 120]:
		host.hero.x = 400
		host.facing = 1
		rig.cut(host)
		host.velocity = Vector2(180, 0)
		for i in rate:
			host.hero.x += 180.0 / rate
			rig.track(host, 1.0 / rate)
		ends.append(rig.position.x)
	check(ends.max() - ends.min() <= 6, "same path at 30, 60 and 120 Hz %s" % [ends])
	# Bounds, from any position.
	for x in [-500, 0, 65, 560, 1100, 5000]:
		host.hero.x = x
		rig.cut(host)
		_move(host, rig, Vector2.ZERO, 5)
		check(rig.view_rect().position.x >= 0 and rig.view_rect().end.x <= 1120.5, "horizontal bounds")
		rig.place(host, x)
		check(rig.position.x >= 0 and rig.view_rect().end.x <= 1120.5, "manual placement stays in bounds")
	made[2].free()


func _vertical() -> void:
	var made := _host(Rect2(0, -224, 1120, 704))
	var host: Host = made[0]
	var rig: Rig = made[1]
	var floor_at := rig.world_to_screen(Vector2(0, 300)).y
	check(floor_at > 235 and floor_at < 250, "floor rests above the thumb controls")
	host.hero = Vector2(560, -60)
	_move(host, rig, Vector2.ZERO, 120)
	check(rig.position.y == -224 or absf(rig.world_to_screen(host.hero).y - 360 * Rig.HERO_LINE) < 3, "climbing reframes the hero")
	check(rig.position.y >= -224, "ceiling")
	# A terminal fall and a launch keep the whole hero on screen every step.
	for speed in [900, -900]:
		host.velocity.y = speed
		while host.hero.y != (300.0 if speed > 0 else -60.0):
			host.hero.y = clampf(host.hero.y + speed * STEP, -60, 300)
			rig.track(host, STEP)
			var feet := rig.world_to_screen(host.hero).y
			check(feet < 345 and feet > 60, "hero visible at speed %d, feet at %.0f" % [speed, feet])
		host.velocity.y = 0
		_move(host, rig, Vector2.ZERO, 120)
	host.hero.y = 300
	_move(host, rig, Vector2.ZERO, 200)
	check(is_equal_approx(rig.world_to_screen(Vector2(0, 300)).y, floor_at), "settles back on the floor line")
	made[2].free()


# The real campaign scene in every supported landscape shape.
func _layouts() -> void:
	for aspect in ASPECTS:
		var port := SubViewport.new()
		port.size = ASPECTS[aspect]
		root.add_child(port)
		var game = load("res://main.tscn").instantiate()
		port.add_child(game)
		await process_frame
		game.set_physics_process(false)
		game.start_run(601)
		var mobile = game.get_node("Mobile")
		var stick: Vector3 = mobile.layout.circle("joystick", mobile.area)
		for x in [65.0, 560.0, 1090.0]:
			game.hero = Vector2(x, 300)
			game.camera.cut(game)
			game.player_visual.sync_from_game(game)
			var feet: Vector2 = game.camera.world_to_screen(game.hero)
			check(near(game.player_visual.global_position, feet), aspect + " player visual")
			check(feet.x > 0 and feet.x < port.size.x, aspect + " hero on screen")
			check(game.camera.view_rect().end.x <= 1120.5 and game.camera.position.x >= 0, aspect + " bounds")
			# Chest height is what the thumb used to cover at the room entrance.
			check((feet - Vector2(0, 28)).distance_to(Vector2(stick.x, stick.y)) > stick.z, aspect + " joystick clears the hero at %d" % x)
			_hud(game, aspect)
		check(mobile.safe == Rect2(Vector2.ZERO, port.size), aspect + " controls use the whole screen")
		port.free()


func _hud(game, label: String) -> void:
	var hud: Node2D = game.get_node("HUD")
	check(hud.get_global_transform().is_equal_approx(Transform2D.IDENTITY), label + " HUD stays in screen space")
	check(hud.surface.get_global_transform_with_canvas().is_equal_approx(Transform2D.IDENTITY), label + " HUD surface stays fixed")
	check(game.get_node("Mobile") is CanvasLayer and game.get_node("Mobile").transform == Transform2D.IDENTITY, label + " controls stay in screen space")


func _rooms() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	for version in [1, 2]:
		game.start_world(World.new(601, version))
		for index in game.campaign.graph.size():
			# Leave the last room scrolled far away before each entry.
			game.camera.place(game, 9999)
			game.campaign.current = index
			game.load_room()
			var data: Dictionary = game.campaign.room()
			var camera: Rig = game.camera
			check(camera.position.x == 0, "%s starts at its entrance" % data.room_id)
			check(camera.bounds.size.x == data.width and camera.floor_y == data.ground_y, "%s bounds come from the room" % data.room_id)
			check(camera.world_to_screen(game.hero).x > 0, "%s hero visible" % data.room_id)
			_hud(game, data.room_id)
			for ledge in data.platforms:
				game.hero = Vector2(ledge.get_center().x, ledge.position.y)
				game.velocity = Vector2.ZERO
				for i in 120:
					camera.track(game, STEP)
				# 44 pixels of screen belong to the HUD bar, a hero is 55 tall.
				check(camera.world_to_screen(game.hero - Vector2(0, 55)).y >= 44, "%s head clears the HUD on ledge %s" % [data.room_id, ledge])
				check(camera.view_rect().position.y >= minf(0, game.traversal.ceiling), "%s ceiling" % data.room_id)
	game.free()


func _scenes() -> void:
	var directory := "user://ashbound"
	if DirAccess.dir_exists_absolute(directory):
		push_error("Set XDG_DATA_HOME to an empty directory for the scene transitions")
		failures += 1
		return
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await physics_frame
	var hub = router.current
	check(is_equal_approx(hub.scale.x, Rig.ZOOM) and hub.camera.position.x == 0, "Sanctuary")
	hub.set_physics_process(false)
	for x in [198.0, 979.0]:
		hub.hero.x = x
		hub.camera.cut(hub)
		hub._physics_process(0.0)
		var id: String = hub.nearby_npc()
		check(id != "", "NPC in reach at %d" % x)
		var npc: Node2D = hub.get_node("Hall/" + id)
		check(absf(npc.global_position.x - hub.camera.world_to_screen(Vector2(hub.Hall.STATIONS[hub.IDS.find(id)], 300)).x) < 1, id + " stands where the camera says")
		var prompt: Label = hub.get_node("Interface/Prompt")
		check(absf(prompt.position.x + 78 - npc.global_position.x) < 1, id + " prompt sits over the NPC")
	router.open_training()
	await physics_frame
	await physics_frame
	var hall = router.current
	check(hall.scale == Vector2.ONE and hall.position == Vector2.ZERO and hall.camera_x == 0, "Training Chamber is one fixed screen")
	router.show_refuge()
	await physics_frame
	check(router.current.camera.position.x == 0 and is_equal_approx(router.current.scale.x, Rig.ZOOM), "back in Sanctuary")
	router._open_campaign(false)
	await physics_frame
	var game = router.current
	game.set_physics_process(false)
	check(game.playing and game.camera.position.x == 0 and is_equal_approx(game.scale.x, Rig.ZOOM), "new run")
	_hud(game, "new run")
	game.hero.x = 1000
	for i in 90:
		game.camera.track(game, STEP)
	check(game.camera.position.x > 300, "scrolled before travelling")
	for enemy in game.enemies:
		enemy.hp = 0
	game._simulate(STEP)
	var left: int = game.campaign.current
	game._travel(game.campaign.routes()[0])
	check(game.campaign.current != left, "travelled")
	check(game.camera.position == Vector2(0, roundf(game.camera._rest())), "travel resets the view")
	var room_id: String = game.campaign.room().room_id
	game.hero.x = 900
	game.camera.cut(game)
	router.show_refuge()
	await physics_frame
	router._open_campaign(true)
	await physics_frame
	game = router.current
	check(game.playing and game.campaign.room().room_id == room_id, "saved run continues")
	check(game.camera.position.x == 0 and is_equal_approx(game.scale.x, Rig.ZOOM), "saved run starts framed on its entrance")
	_hud(game, "continue")
	router.show_refuge()
	router.free()
	paused = false
