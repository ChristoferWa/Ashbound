extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = preload("res://main.gd").new()
	for index in 3:
		game.room = index
		game.load_room()
		var art = load("res://environment/room_%d.tscn" % index).instantiate()
		root.add_child(art)
		assert(art.room == index and art.ledges == game.platforms)
		assert(art.FLOOR_Y == game.GROUND and game.WIDTH == 1120)
		assert(art.pillars.size() == art.heights.size())
		art.set_platforms(game.platforms)
		for offset in [0.0, 237.75, 480.0]:
			art.set_camera_x(offset)
			await process_frame
			assert(art.layers.back().position.x == -roundf(offset))
			assert(art.layers.front().position.x == -roundf(offset * 0.12))
		art.free()
	game.free()
	print("Citadel room checks passed")
	quit()
