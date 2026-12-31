extends SceneTree

# Real runtime frames for docs/CAMERA_091.md. Runs on the old and new camera.
#   xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 -s tests/camera/capture.gd -- <directory>
# Add `expand` and a wider --resolution to preview 19.5:9 or 20:9.
# Set XDG_DATA_HOME to an empty directory first: it starts from a new profile.

var output: String

func _initialize() -> void:
	run.call_deferred()

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func save(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))

func room_index(world, test: Callable) -> int:
	for i in world.graph.size():
		if test.call(world.graph[i].room):
			return i
	return 0

func show_room(game, index: int, hero: Vector2, facing := 1) -> void:
	game.campaign.current = index
	game.load_room()
	game.set_physics_process(false)
	game.hero = hero
	game.velocity = Vector2.ZERO
	game.facing = facing
	game.invulnerable = 99
	# Settle the camera only. Enemies hold still so both versions match.
	var foes: Array = game.enemies.duplicate()
	game.enemies.clear()
	for i in 90:
		game.velocity = Vector2.ZERO
		game.hero = hero
		game._simulate(1 / 60.0)
	game.enemies.assign(foes)
	game.invulnerable = 0
	game.player_visual.sync_from_game(game)
	game.art.set_camera_x(game.camera_x)
	game.set_physics_process(false)
	await ticks(3)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	if "expand" in args:
		# Preview only: the shipped project letterboxes to 16:9.
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DirAccess.make_dir_recursive_absolute(output)
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await ticks(30)
	await save("sanctuary")
	router.open_training()
	await ticks(20)
	await save("training")
	router.current.return_requested.emit()
	await ticks(10)
	router._open_campaign(false)
	var game = router.current
	await ticks(10)
	await save("run_start")
	game.set_process(false)
	var world = load("res://world/run.gd").new(601, 2)
	world.enter()
	game.campaign.graph = world.graph
	game.saves.checkpoint.cleared = true
	var tall := room_index(world, func(r): return r.encounter_type == "combat" and r.platforms.any(func(p): return p.position.y < 135))
	var ledge: Rect2 = world.graph[tall].room.platforms[0]
	for p in world.graph[tall].room.platforms:
		if p.position.y < ledge.position.y:
			ledge = p
	await show_room(game, tall, Vector2(ledge.get_center().x, ledge.position.y))
	await save("vertical")
	var boss := room_index(world, func(r): return r.encounter_type == "boss" and r.biome_id > 4)
	await show_room(game, boss, Vector2(420, 300))
	await save("boss")
	var fight := room_index(world, func(r): return r.encounter_type == "combat" and r.biome_id == 1)
	await show_room(game, fight, Vector2(560, 300))
	for i in game.enemies.size():
		var ai = game.enemies[i].brain
		if game.enemies[i].kind < 4:
			ai.state = ai.State.WINDUP
			ai.attack = "Strike"
			ai.anticipation = 1.0
			ai.remaining = 0.4
	game.arrows.append({"p": Vector2(640, 272), "v": -220.0})
	game.drops.append({"x": 500.0, "rarity": 1, "weapon": 1, "item": game.gear.current(0)})
	game.burst(Vector2(600, 270), Color("f0c77e"))
	game.queue_redraw()
	await ticks(2)
	await save("combat")
	quit()
