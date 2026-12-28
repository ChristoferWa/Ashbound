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
	for step in 24:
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
