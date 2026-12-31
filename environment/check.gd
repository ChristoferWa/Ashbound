extends SceneTree

const Renderer := preload("res://environment/biome.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var game = preload("res://tests/legacy_fixture.gd").create(preload("res://main.gd"))
	root.add_child(game)
	game.set_physics_process(false)
	for index in 3:
		game.room = index
		game.load_room()
		check(game.art.biome_id == index, "room mapping")
		check(game.art.platforms == game.platforms, "host platform snapshot")
		check(game.art.ground_y == game.GROUND and game.art.width == game.WIDTH, "host dimensions")
	game.free()
	var art: Renderer = load("res://environment/room_3.tscn").instantiate()
	var data: Array[Rect2] = []
	for i in 11:
		data.append(Rect2(7 + i * 165, 121 + i * 7, 147, 11))
	art.configure(Renderer.Biome.CRYPT, 2047, 268, data, 237.75)
	root.add_child(art)
	data.clear()
	check(art.platforms.size() == 11 and art.ground_y == 268, "configure before ready")
	check(art.layers.back().position.x == -238, "initial offset")
	check(art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "pixel filtering")
	for id in Renderer.NAMES.size():
		art.configure(id, 347, 242, data)
		check(art.platforms.is_empty(), "empty room")
		for tex in art.textures:
			check(tex != null and tex.resource_path.contains(Renderer.NAMES[id]), "biome art")
		art.set_platforms([Rect2(13, 184, 71, 8)])
		art.configure(id, 5200, 311, art.platforms)
		for offset in [0.0, 237.75, 4560.0]:
			art.set_camera_x(offset)
			await process_frame
			check(art.layers.back().position.x == -roundf(offset), "solid alignment")
			check(art.layers.front().position.x == -roundf(offset * 0.12), "parallax")
		check(art.get_child_count() == 5, "reuse layers")
		for child in art.get_children():
			check(not child is CollisionObject2D, "render only")
	var before := art.frame
	art._process(0.1)
	check(art.frame > before, "animation clock")
	art.free()
	print("Environment failures: ", failures)
	quit(int(failures > 0))
