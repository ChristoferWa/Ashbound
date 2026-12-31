extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = preload("res://tests/legacy_fixture.gd").create(preload("res://main.gd"))
	root.add_child(game)
	game.set_physics_process(false)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = game.buttons.right
	game._input(touch)
	assert(game.fingers[0] == "right")
	var drag := InputEventScreenDrag.new()
	drag.position = game.buttons.left
	game._input(drag)
	assert(game.fingers[0] == "left")
	touch.index = 1
	touch.position = game.buttons.dodge
	game._input(touch)
	assert(game.cooldown > 0 and game.fingers.size() == 2)
	game.perform("parry")
	assert(game.parry == 0)
	touch.pressed = false
	game._input(touch)
	assert(game.fingers.size() == 1)
	game.hp = 63
	game.drops.append({"x":65, "weapon":1, "rarity":0})
	game.drops.append({"x":85, "weapon":2, "rarity":1})
	assert(game.get_node("HUD")._pickup().weapon == 2)
	game.attack_time = 0.21
	game.burst(Vector2(130, 270), Color.GOLD)
	await _frame("combat")
	game.perform("loot")
	assert(game.rarity == 1 and game.weapon == 2)
	game.hp = 0
	await _frame("defeat")
	game.perform("jump")
	assert(game.hp == 100)
	game.room = 2
	game.won = true
	await _frame("victory")
	game.perform("attack")
	assert(not game.won)
	print("HUD smoke passed")
	quit()

func _frame(state: String) -> void:
	await physics_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/" + state + ".png")
