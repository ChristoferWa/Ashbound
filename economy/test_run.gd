extends SceneTree

const Run = preload("res://economy/run.gd")
const Field = preload("res://encounters/field.gd")
const Item = preload("res://items/item.gd")
const MobileGame = preload("res://main.tscn")

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	if not transactions() or not healing() or not chests() or not await mobile() or not demo():
		quit(1)
		return
	print("PASS economy, pickups, encounters, merchant UI and survival")
	quit()

func transactions() -> bool:
	for seed_value in 40:
		for biome in range(1,5):
			var a := Run.new(seed_value)
			var b := Run.new(seed_value)
			b.stock("other", 2)
			var rows := a.stock("shop", biome)
			var clone := b.stock("shop", biome)
			assert(rows.size() == 5)
			assert(rows[0].item.title != rows[1].item.title)
			assert(rows[2].item.slot == Item.Slot.SHIELD)
			for i in 3:
				assert(rows[i].item.rarity <= biome)
				assert(rows[i].item.label() == clone[i].item.label())
				assert(rows[i].price == clone[i].price and rows[i].price > 0)
	var run := Run.new(52)
	var view := run.stock("m", 1)
	var price: int = view[0].price
	var title: String = view[0].item.title
	view[0].price = 0
	view[0].item.title = "spoof"
	assert(not run.buy("missing", 0) and not run.buy("m",-1) and not run.buy("m",5))
	run.gold = price - 1
	assert(not run.buy("m",0) and run.gold == price - 1 and run.bag.is_empty())
	run.gold += 1
	assert(run.buy("m",0) and run.gold == 0 and run.bag[0].title == title)
	run.gold = 500
	assert(not run.buy("m",0) and run.gold == 500 and run.bag.size() == 1)
	assert(run.stock("m",4)[0].sold)
	assert(not run.buy("m",3) and run.gold == 500)
	run.flask.charges = 0
	assert(run.buy("m",3) and run.gold == 500 - view[3].price)
	assert(not run.buy("m",3) and run.flask.charges == 1)
	assert(run.buy("m",4))
	assert(run.absorb(0) == 0 and run.absorb(16) == 4 and run.absorb(16) == 16)
	assert(not run.buy("m",4))
	assert(run.buy("m",2) and run.bag.back().slot == Item.Slot.SHIELD)

	return true

func healing() -> bool:
	var run := Run.new(1)
	var f := run.flask
	assert(f.charges == 2 and not f.begin(0,100) and not f.begin(100,100))
	assert(f.begin(30,100) and not f.begin(30,100))
	assert(f.advance(0.3,30,100) == 30)
	assert(f.advance(0.4,29,100) == 29 and f.charges == 2)
	f.advance(1,29,100)
	assert(f.begin(29,100))
	assert(f.advance(1,29,100,true) == 29 and f.charges == 2)
	f.advance(1,29,100)
	assert(f.begin(29,200))
	assert(f.advance(1,29,200) == 89 and f.charges == 1)
	assert(not f.begin(89,200))
	f.advance(5,89,200)
	assert(f.begin(190,200) and f.advance(1,190,200) == 200)
	f.advance(5,25,200)
	assert(not f.begin(25,200))
	assert(run.rest("camp") and not run.rest("camp") and f.charges == 1)
	assert(run.transition_hp(98,100) == 100 and run.transition_hp(0,100) == 0)
	run.transition_amount = 0
	assert(run.transition_hp(35,100) == 35)

	return true

func chests() -> bool:
	var hero := Vector2.ZERO
	var rewards := []
	for iteration in 2:
		var run := Run.new(42)
		run.chest("a","cache",2,hero,["guard"])
		run.chest("a","cache",4,hero)
		assert(not run.open("a","cache",hero))
		run.defeat("a","guard",2,hero,true)
		run.defeat("a","guard",2,hero,true)
		assert(run.nearby("a",hero).size() == 2)
		assert(not run.open("a","cache",Vector2(49,0)))
		assert(run.open("a","cache",hero) and not run.open("a","cache",hero))
		var ids := run.nearby("a",hero)
		for id in ids:
			assert(not run.collect("b",hero,id,true))
			assert(not run.collect("a",Vector2(100,0),id,true))
			assert(run.collect("a",hero,id) == (ids[id] != "gear"))
			if ids[id] == "gear":
				assert(run.collect("a",hero,id,true))
			assert(not run.collect("a",hero,id,true))
		assert(run.bag.size() == 1 and run.materials.ore == 5)
		rewards.append([run.gold,run.bag[0].label()])
		run.chest("a","ordinary",1,hero)
		assert(run.open("a","ordinary",hero))
	assert(rewards[0] == rewards[1])

	return true

func mobile() -> bool:
	var game = MobileGame.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var controls = game.get_node("Mobile")
	var field := Field.new()
	game.add_child(field)
	field.set_physics_process(false)
	var original = game.gear.current(Item.Slot.WEAPON)
	field.bind(game,controls,Vector2(0.7,0.6),Vector2(0.4,0.6))
	field.start(990)
	field.enter("room",1,[{kind="merchant",id="shop",point=game.hero}])
	controls.layout.automatic = false
	field.slain("one",game.hero,true)
	field._physics_process(0.1)
	assert(field.run.gold == 0 and field.run.materials.is_empty())
	controls.action_pressed.emit("interact")
	assert(field.run.gold > 0 and field.run.materials.ore == 2)
	controls.layout.automatic = true
	field.slain("two",game.hero,true)
	field._physics_process(0.1)
	assert(field.run.materials.ore == 4 and field.run.nearby("room",game.hero).is_empty())
	game.hp = 25
	var circle: Vector3 = controls.layout.circle("heal", controls.area)
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 3
		touch.position = Vector2(circle.x, circle.y)
		touch.pressed = down
		root.push_input(touch, true)
	assert(field.run.flask.remaining > 0)
	field._physics_process(0.25)
	assert(game.hp == 25)
	field._physics_process(0.5)
	assert(game.hp == 55)
	field.run.gold = 300
	controls.action_pressed.emit("interact")
	assert(paused and field.market.visible)
	await process_frame
	await process_frame
	assert(controls.safe.encloses(field.market._panel.get_global_rect()))
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/market.png")
	field.market._buy.pressed.emit()
	var balance := field.run.gold
	field.market._buy.pressed.emit()
	assert(balance < 300 and field.run.gold == balance and field.run.bag.size() == 1)
	assert(game.gear.current(Item.Slot.WEAPON) == original)
	field.market.close()
	assert(not paused)
	controls.action_pressed.emit("interact")
	assert(field.market._buy.disabled)
	field.market.close()
	game.hero.x += 120
	controls.action_pressed.emit("interact")
	assert(paused and controls.mode == controls.Mode.COMPARE)
	controls.resume()
	assert(field.run.bag.size() == 1)
	controls.action_pressed.emit("interact")
	controls.get_node("Comparison/Take").pressed.emit()
	assert(field.run.bag.is_empty() and game.gear.current(Item.Slot.WEAPON) != original)
	field.start(12)
	assert(not paused and field.run.gold == 0 and field.run.bag.is_empty())
	game.free()
	await process_frame

	return true

func demo() -> bool:
	var game = preload("res://encounters/run_demo.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var field = game.field
	field.set_physics_process(false)
	game.hero.x = game.enemies[0].x
	game.enemies[0].hp = 0
	game._simulate(0.016)
	field._physics_process(0.016)
	field.action("interact")
	assert(field.run.gold > 0)
	var wallet: int = field.run.gold
	game._simulate(0.016)
	field.action("interact")
	assert(field.run.gold == wallet)
	game.hp = 60
	field.action("heal")
	game.hurt_player(10)
	field._physics_process(1.0)
	assert(game.hp == 50 and field.run.flask.charges == 2)
	for enemy in game.enemies:
		enemy.hp = 0
	game.hero.x = game.WIDTH - 30
	game._simulate(0.016)
	assert(game.room == 1 and game.hp == 55 and field.run.gold == wallet)
	game.reset_game()
	assert(game.room == 0 and field.run.gold == 0 and field.run.flask.charges == 2)
	game.free()
	return true
