extends SceneTree

const Loot = preload("res://items/loot.gd")
const Item = preload("res://items/item.gd")


func _initialize() -> void:
	_run.call_deferred()


func _tap(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var game = preload("res://inventory/run.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var mobile = game.get_node("Mobile")
	var panel = game.inventory_ui
	game.start_run(87)
	var start = game.gear.current(0)
	var replay := Loot.new(87)
	game.biome = 4
	game.spawn_drop(game.hero.x)
	var drop = game.drops[0]
	var expected := replay.roll(4)
	assert(drop.item.label() == expected.label() and drop.item.affixes == expected.affixes)
	for i in 3:
		mobile._loot()
		assert(paused and mobile.get_node("Comparison").visible)
		mobile.resume()
		assert(is_same(game.drops[0], drop))
	mobile._loot()
	panel.store_button.pressed.emit()
	assert(not paused and game.drops.is_empty() and game.gear.current(0) == start)
	assert(game.gear.carried() == [drop.item])
	game.equip_drop(drop)
	assert(game.gear.current(0) == start)
	var axe := Loot.make_item(Loot.catalog[5], Item.Tier.LEGENDARY, false)
	game.drops.append({"item": axe, "x": game.hero.x, "rarity": 4, "weapon": 5})
	game.perform("loot")
	assert(game.gear.current(0) == start)
	for i in 3:
		mobile.pause_game()
		await process_frame
		await process_frame
		_tap(mobile.get_node("Menu/Inventory"))
		assert(paused and panel.visible)
		await process_frame
		await process_frame
		_tap(panel.list.get_child(3))
		assert("vs Common Greatsword" in panel.details.text)
		await process_frame
		assert(panel.get_rect().size.x <= mobile.safe.size.x)
		assert(panel.get_rect().size.y <= mobile.safe.size.y)
		panel.close()
		mobile.resume()
	assert(game.loot.roll(4).label() == replay.roll(4).label())
	mobile.pause_game()
	panel.open()
	game.attack_time = .2
	panel._select(axe)
	assert(panel.equip_button.disabled)
	game.attack_time = 0
	panel._select(axe)
	panel.equip_button.pressed.emit()
	assert(game.gear.current(0) == axe and game.weapon == 5 and game.rarity == 4)
	assert(game.gear.carried().has(start))
	panel._select(start)
	panel.discard_button.pressed.emit()
	assert(start in game.gear.carried())
	panel.discard_button.pressed.emit()
	assert(not start in game.gear.carried())
	if "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/pack.png")
	panel.close()
	mobile.resume()
	game.perform("attack")
	assert(is_equal_approx(game.attack_duration, 1.0 / axe.stat("speed")))
	assert(game.move.w == roundf(axe.stat("damage")) and game.move.z == axe.reach)
	game.reset_game()
	var shield := Loot.make_item(Loot.catalog[6], Item.Tier.EPIC, true)
	game.drops.append({"item": shield, "x": game.hero.x, "rarity": 3, "weapon": 0})
	mobile._loot()
	mobile.get_node("Comparison/Take").pressed.emit()
	assert(game.gear.current(1) == shield and game.gear.carried().size() == 1)
	assert(game.drops.is_empty() and not paused)
	game.reset_game()
	assert(game.gear.carried().is_empty() and game.weapon == 0 and game.biome == 1)
	print("PASS pause, compare, carry, equip, discard and replay")
	quit()
