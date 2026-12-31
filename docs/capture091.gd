extends SceneTree

func _initialize():
	run.call_deferred()

func capture(label):
	for width in [1280,1560,1600]:
		root.position = Vector2i.ZERO
		root.size = Vector2i(width,720)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var frame = DisplayServer.screen_get_image(0).get_region(Rect2i(root.position,root.size))
		assert(frame.save_png("res://docs/qa091/%s-%d.png" % [label,width]) == OK)

func run():
	for path in ["release/router","training/chamber","traversal/demo","persistence/campaign"]:
		var game = load("res://"+path+".tscn").instantiate()
		root.add_child(game)
		await process_frame
		game.set_physics_process(false)
		match path:
			"release/router":
				await capture("sanctuary")
			"training/chamber":
				game.configure_targets("group")
				await capture("training")
			"traversal/demo":
				game.hero = Vector2(410,0)
				game.camera.cut(game)
				game.art.set_camera_x(game.camera_x)
				game.player_visual.sync_from_game(game)
				await capture("vertical")
			_:
				game._new_run()
				game.start_run(91)
				game.field.set_physics_process(false)
				game.hero.x = 250
				game._simulate(.016)
				game.player_visual.sync_from_game(game)
				await capture("citadel")
				game.Registry.spawn(game,330,0)
				game.Registry.spawn(game,440,1)
				game.perform("attack")
				game._simulate(.05)
				await capture("combat")
				for frame in 30:
					game._simulate(1.0/60)
				game.spawn_drop(game.hero.x)
				game.get_node("Mobile")._process(0)
				game.get_node("Mobile")._interact()
				await capture("loot")
				paused = false
				game.get_node("Mobile").resume()
				for i in game.campaign.graph.size():
					if game.campaign.graph[i].room.biome_id == 5:
						game.campaign.current = i
						game.load_room()
						game._simulate(.016)
						game.player_visual.sync_from_game(game)
						await capture("frozen")
						break
				game.enemies.clear()
				game.visuals.clear()
				var boss = game.Registry.spawn(game,410,40)
				boss.brain._begin(game,boss,"Ice spires")
				game._simulate(.016)
				game.queue_redraw()
				game.get_node("HUD")._physics_process(0)
				await capture("boss")
		game.free()
	quit()
