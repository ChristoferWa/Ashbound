extends SceneTree
const Chamber = preload("res://training/chamber.tscn")

func _initialize():
	run.call_deferred()

func capture(file: String):
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://training/"+file+".png")

func run():
	var chamber = Chamber.instantiate()
	root.add_child(chamber)
	chamber.set_physics_process(false)
	chamber.configure_targets("group")
	chamber.perform("attack")
	for i in 20:
		chamber._physics_process(1.0/60)
	await capture("group")
	chamber.configure_targets("sparring")
	for i in 82:
		chamber._physics_process(1.0/60)
	await capture("sparring")
	chamber.get_node("Display").setup()
	await capture("setup")
	chamber.get_node("Display").close()
	chamber.free()
	quit()
