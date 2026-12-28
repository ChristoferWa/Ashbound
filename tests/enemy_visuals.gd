extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for room in 3:
		game.room = room
		game.load_room()
		var original = game.enemies
		for state in ["move","windup","strike","hurt","dead"]:
			for i in original.size():
				var e = original[i]
				e.x = 95 + i * 145
				e.dir = 1 if i % 2 else -1
				e.timer = {"move":0.0,"windup":0.5,"strike":-0.55,"hurt":0.0,"dead":0.0}[state]
				e.hurt = 0.16 if state == "hurt" else 0.0
				if state == "dead": e.hp = 0
				game.visuals[i].advance(e, 0.12)
				assert(game.visuals[i].frames.all(func(frame): return frame != null))
				assert(game.visuals[i].death.all(func(frame): return frame != null))
			var snapshot = original.duplicate(true)
			game.queue_redraw()
			await process_frame
			await process_frame
			assert(is_same(game.enemies, original) and original == snapshot)
			assert(game.cleared() == (state == "dead"))
	print("PASS")
	quit()
