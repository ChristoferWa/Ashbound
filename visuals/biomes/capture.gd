extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var gallery = preload("res://visuals/biomes/gallery.tscn").instantiate()
	root.add_child(gallery)
	gallery.bar.hide()
	for id in range(5,9):
		gallery.id = id
		gallery.refresh()
		await process_frame
		await RenderingServer.frame_post_draw
		var path = "res://visuals/biomes/" + gallery.art.IDS[id-1] + ".png"
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
	quit()
