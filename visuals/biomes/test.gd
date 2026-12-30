extends SceneTree

const Art = preload("res://visuals/biomes/environment.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var gallery = preload("res://visuals/biomes/gallery.tscn").instantiate()
	root.add_child(gallery)
	var art: Art = gallery.art
	for invalid in [0, 9, -1, "unknown"]:
		check(not art.configure_room({"biome_id":invalid}, 0), "invalid ID accepted")
	for id in range(1,9):
		gallery.id = id
		gallery.refresh()
		await process_frame
		check(art.biome == id, "gallery ID")
		if id <= 4:
			check(art.legacy.biome_id == id - 1 and art.legacy.textures.size() == 4, "legacy adapter")
			for tex in art.legacy.textures:
				check(tex != null, "legacy texture")
			continue
		var room := {"biome_id": ["frozen_bastion","ember_depths","forsaken_cathedral","hollow_realm"][id-5],
			"platforms":[{"bounds":Rect2(114,75,93,13)}],
			"terrain":[Rect2(0,300,510,60), Rect2(601,300,519,60)],
			"hazards":[{"bounds":Rect2(320,270,30,30)}]}
		var mids := {}
		for seed_value in [-1,0,1]:
			var roles := {}
			for category in ["combat","boss","treasure","secret"]:
				room.category = category
				var original := room.duplicate(true)
				check(art.configure_room(room,seed_value), "stable ID")
				check(art.biome == id and art.layers.size() == 5, "layer setup")
				check(art.textures.size() == 7, "loaded resources")
				for tex in art.textures:
					check(tex != null and tex.get_width() > 0, "missing texture")
				var snapshot := art.textures.duplicate()
				mids[snapshot[1].resource_path] = true
				roles[snapshot[6].resource_path] = true
				art.configure_room(room,seed_value,100)
				await process_frame
				check(art.textures == snapshot, "deterministic resource choices")
				for index in 4:
					check(art.layers[index].position.x == -240 + round(140 * Art.SPEED[index]) if index < 3 else art.layers[index].position.x == -100, "parallax offset")
				check(art.anchors[0].position == Vector2(235,285), "hazard center")
				check(room == original and art.terrain == room.terrain and art.platforms[0] == room.platforms[0].bounds, "geometry changed")
				check(art.find_children("*","CollisionObject2D",true,false).is_empty(), "physics body created")
			check(roles.size() == 4, "category variants")
		check(mids.size() == 3, "seed variants")
	gallery.queue_free()
	await process_frame
	print("Biome gallery failures: ", failures)
	quit(1 if failures else 0)
