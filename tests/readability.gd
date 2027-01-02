extends SceneTree

const Registry = preload("res://enemies/expansion/registry.gd")
const Bosses = preload("res://bosses/expansion_090/classification.gd")
const Visual = preload("res://visuals/enemy_visual.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	const Swing = preload("res://vfx/longsword.gd")
	const Weapons = preload("res://combat/weapons.gd")
	const Item = preload("res://items/item.gd")
	for weapon in Weapons.NAMES.size():
		for tier in Item.Tier.values():
			var special: bool = weapon == Weapons.LONGSWORD and tier in [Item.Tier.EPIC, Item.Tier.LEGENDARY]
			assert(Swing.enabled(weapon, tier) == special)
	var game = load("res://persistence/campaign.tscn").instantiate()
	game.save_directory = "user://readability-%d" % Time.get_ticks_usec()
	root.add_child(game)
	game._new_run()
	assert(game.playing)
	game.set_physics_process(false)
	game.field.set_physics_process(false)
	var hud = game.get_node("HUD")
	var mobile = game.get_node("Mobile")
	var fx = game.get_node("CombatEffects")
	fx.set_physics_process(false)
	for key in hud.SLOTS:
		for other in hud.SLOTS:
			if key != other:
				assert(not hud.SLOTS[key].intersects(hud.SLOTS[other]))
	for width in [1280,1560,1600]:
		root.size = Vector2i(width,720)
		await process_frame
		mobile.reflow()
		var bar: Rect2 = hud.toolbar(mobile.safe)
		assert(mobile.safe.encloses(bar))
		assert(not bar.intersects(mobile.get_node("Gear").get_rect()))
		assert(not bar.intersects(mobile.area))
		for key in mobile.layout.entries:
			var circle: Vector3 = mobile.layout.circle(key,mobile.area)
			assert(circle.y-circle.z >= bar.end.y)
	var original: Rect2 = mobile.safe
	mobile.safe = original.grow_individual(-20,-8,-16,-4)
	hud._physics_process(0)
	assert(hud.status.safe == mobile.safe and mobile.safe.encloses(hud.toolbar(mobile.safe)))
	mobile.reflow()
	var transform: Transform2D = hud.surface.get_global_transform_with_canvas()
	root.canvas_transform = Transform2D(0,Vector2(.86,.86),0,Vector2(12,5))
	game.position.y = -15
	assert(hud.surface.get_global_transform_with_canvas() == transform)
	assert(fx.get_global_transform_with_canvas() != transform)
	root.canvas_transform = Transform2D.IDENTITY
	game.position.y = 0
	game.hero = Vector2(260,300)
	game.player_visual.sync_from_game(game)
	for kind in Bosses.ALL:
		game.enemies.clear()
		game.visuals.clear()
		var e := Registry.spawn(game,410,kind)
		hud._physics_process(0)
		assert(not hud.status.title.is_empty() and hud.status.health == e.max_hp)
		e.hp = 0
		hud._physics_process(0)
		assert(hud.status.title.is_empty())
	game.enemies.clear()
	game.visuals.clear()
	var boss := Registry.spawn(game,410,40)
	var ai = boss.brain
	ai._begin(game,boss,"Ice spires")
	assert(Visual.warning_progress(ai) == 0)
	ai.remaining = ai.anticipation * .4
	assert(is_equal_approx(Visual.warning_progress(ai),.6))
	hud._physics_process(0)
	assert("Ice spires" in hud.status.title)
	assert("READY" in hud.status.skill)
	game.ability.cooldown = 2.45
	game.field.run.flask.charges = 1
	game.field.run.flask.cooldown = 1.25
	hud._physics_process(0)
	assert("2.5s" in hud.status.skill and "1/" in hud.status.flask and "1.3s" in hud.status.flask)
	fx._physics_process(0)
	game.hp -= 17
	boss.hp -= 33
	fx._physics_process(.01)
	assert(fx.numbers.size() == 2 and fx.numbers[0].text == "-17" and fx.numbers[1].text == "33")
	boss.hp -= 12
	fx._physics_process(.05)
	assert(fx.numbers[2].p.y < fx.numbers[1].p.y)
	game.queue_redraw()
	if "--capture" in OS.get_cmdline_user_args():
		for width in [1280,1560,1600]:
			root.position = Vector2i.ZERO
			root.size = Vector2i(width,720)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			# Include the actual stretch bars outside the rendered viewport.
			var region := Rect2i(root.position, root.size)
			assert(region.size == Vector2i(width,720))
			var screen := DisplayServer.screen_get_image(0)
			assert(Rect2i(Vector2i.ZERO,screen.get_size()).encloses(region))
			assert(screen.get_region(region).save_png("/tmp/combat-%d.png" % width) == OK)
	ai.state = ai.State.RECOVER
	hud._physics_process(0)
	assert(Visual.warning_progress(ai) < 0 and not "Ice spires" in hud.status.title)
	game.won = true
	hud._physics_process(0)
	assert(hud.status.title.is_empty())
	game.won = false
	game.ability.cooldown = 0
	game.field.run.flask.cooldown = 0
	game.enemies.clear()
	game.visuals.clear()
	var guard := Registry.spawn(game,300,0)
	guard.brain.decide(guard,40,0)
	guard.brain.remaining *= .5
	assert(is_equal_approx(Visual.warning_progress(guard.brain),.5))
	hud._physics_process(0)
	assert(hud.status.title.is_empty() and "READY" in hud.status.skill and not "1.3s" in hud.status.flask)
	fx._physics_process(0)
	assert(fx.numbers.is_empty())
	game.queue_redraw()
	if "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("/tmp/guard.png") == OK)
	for i in 30:
		fx._number(game.hero,i+1,false)
	assert(fx.numbers.size() == fx.LIMIT)
	fx._physics_process(fx.LIFE)
	assert(fx.numbers.is_empty())
	fx._number(game.hero,13,false)
	game.load_room()
	fx._physics_process(0)
	hud._physics_process(0)
	assert(fx.numbers.is_empty() and hud.status.title.is_empty())
	var layer = hud.layer
	game.free()
	assert(not is_instance_valid(layer))
	print("Readability passed")
	quit()
