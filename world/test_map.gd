extends SceneTree

func _initialize() -> void:
	exercise.call_deferred()

func exercise() -> void:
	var preview = preload("res://world/preview.tscn").instantiate()
	root.add_child(preview)
	await process_frame
	var map = preview.get_node("Map")
	var clear_button = preview.get_node("Resolve")
	var run = preview.model
	for step in 32:
		if not clear_button.visible or not map.buttons.is_empty():
			push_error("Unexpected preview controls before resolution")
			quit(1)
			return
		clear_button.pressed.emit()
		await process_frame
		if run.finished:
			break
		if map.buttons.is_empty() or map.buttons.size() != run.routes().size():
			push_error("Map does not offer the outgoing edges")
			quit(1)
			return
		for i in map.buttons.size():
			var button: Button = map.buttons[i]
			var info: Dictionary = run.destinations()[i]
			var name_text: String = run.Catalog.NAMES[info.biome_id - 1].trim_prefix("The ")
			if not button.text.contains(name_text) or not button.text.contains(info.risk) or button.text.contains("Secret"):
				push_error("Missing or leaking destination information")
				quit(1)
				return
			if button.size.y < 48 or not map.get_global_rect().encloses(button.get_global_rect()):
				push_error("Route control out of mobile bounds")
				quit(1)
				return
		var choice: int = step % map.buttons.size()
		var target: int = run.routes()[choice]
		map.buttons[choice].pressed.emit()
		await process_frame
		if run.current != target:
			push_error("Travel failed")
			quit(1)
			return
	var ok: bool = run.finished and not clear_button.visible and map.buttons.is_empty()
	print("Map traversal finished: ", ok)
	quit(int(not ok))
