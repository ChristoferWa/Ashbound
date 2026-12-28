extends SceneTree

const Renderer := preload("res://environment/biome.gd")

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var scene := Renderer.new()
	root.add_child(scene)
	scene.set_process(false)
	var ledges: Array[Rect2] = [Rect2(114, 222, 113, 12), Rect2(329, 174, 89, 15), Rect2(508, 239, 96, 12)]
	for id in Renderer.NAMES.size():
		scene.configure(id, 1300, 300, ledges)
		scene._process(0.75)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		# Compare the first solid pixel with the source tile, including odd widths.
		var edge: Color = scene.textures[3].get_image().get_pixel(0, 0)
		for rect in ledges + [Rect2(0, 300, 640, 60)]:
			for x in range(int(rect.position.x), int(rect.end.x)):
				if not image.get_pixel(x, int(rect.position.y)).is_equal_approx(edge):
					push_error("Missing top surface at %d, %d" % [x, rect.position.y])
					quit(1)
					return
		var result := image.save_png("res://environment/previews/%s.png" % Renderer.NAMES[id])
		if result != OK:
			quit(1)
			return
	quit()
