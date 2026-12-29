extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png("res://assets/hub/%s.png" % label)
	print(label, " ", image.get_size(), " ", error_string(result))

func run() -> void:
	var scene = preload("res://hub/refuge.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.35).timeout
	await capture("forge")
	scene.talk()
	await create_timer(0.15).timeout
	await capture("smith")
	scene.select("axe")
	scene.close_panel()
	scene.hero.x = 603
	scene.camera_x = 333
	await create_timer(0.3).timeout
	await capture("relics")
	scene.hero.x = 815
	scene.camera_x = 480
	scene.talk()
	scene.select("bestiary")
	await create_timer(0.15).timeout
	await capture("archive")
	scene.close_panel()
	scene.hero.x = 931
	scene.facing = 1
	scene.camera_x = 480
	await create_timer(0.35).timeout
	await capture("gate")
	scene.talk()
	await create_timer(0.15).timeout
	await capture("departure")
	quit()
