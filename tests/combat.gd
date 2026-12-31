extends SceneTree

const Weapons = preload("res://combat/weapons.gd")
var game

func _initialize() -> void:
	_run.call_deferred()

func _touch(index: int, action: String, pressed := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = game.buttons[action]
	event.pressed = pressed
	game._input(event)

func _run() -> void:
	game = preload("res://tests/legacy_fixture.gd").create(preload("res://combat/game.gd"))
	root.add_child(game)
	game.set_physics_process(false)
	for id in 6:
		game.reset_game()
		game.drops.append({"x": game.hero.x, "weapon": id, "rarity": 0})
		game.perform("loot")
		assert(game.equipped == id and game.weapon == id)
		var target: Dictionary = game.enemies[0]
		target.hp = 500
		target.timer = -10
		game.perform("attack")
		for step in Weapons.CHAINS[id]:
			target.x = game.hero.x + step.z
			var before: int = target.hp
			game._simulate(step.x - .001)
			assert(target.hp == before)
			game._simulate(.002)
			assert(target.hp == before - step.w)
			game._simulate(.1) # hit stop
			game._simulate(step.y - .04)
			game.perform("attack")
			game._simulate(.05)
			assert(target.hp == before - step.w and game.pending_hit)
		assert(game.combo == 1)
		game.perform("dodge")
		assert(game.dodge_time == 0)
		game._simulate(game.move.x + .001)
		game.freeze = 0
		game._simulate(game.attack_time - Weapons.ROLL_WINDOW[id] * .5)
		game.perform("dodge")
		assert(game.dodge_time > 0 and not game.pending_hit)
		await process_frame

	game.reset_game()
	_touch(0, "right")
	_touch(1, "parry")
	game.hurt_player(25)
	assert(game.hp == 100 and game.parry == 0 and game.invulnerable > 0)
	game.invulnerable = 0
	game.hurt_player(10)
	assert(game.hp == 92)
	_touch(1, "parry", false)
	assert(not game.guarding and game.fingers[0] == "right")
	game.reset_game()
	game.perform("jump")
	game.perform("attack")
	assert(game.aerial and game.velocity.y == -270)
	game._simulate(game.move.x + .01)
	assert(not game.pending_hit)
	game.reset_game()
	game.hero.y = 255
	game.hero.x = 150
	game.jumps = 1
	game.enemies[0].x = 110
	game.enemies[1].x = 190
	var first: int = game.enemies[0].hp
	var second: int = game.enemies[1].hp
	_touch(0, "parry")
	_touch(1, "attack")
	assert(game.plunging)
	for i in 12:
		game._simulate(1.0 / 60)
	assert(game.hero.y == game.GROUND and game.jumps == 0)
	assert(game.enemies[0].hp == first - 34 and game.enemies[1].hp == second - 34)
	game.reset_game()
	game.hero = Vector2(220, 210)
	game.jumps = 1
	_touch(0, "parry")
	game.perform("attack")
	game._simulate(.05)
	assert(game.hero.y == 225 and not game.plunging)
	game.reset_game()
	_touch(0, "parry")
	game._simulate(.15)
	game.hurt_player(25)
	assert(game.hp == 80)
	game.reset_game()
	game.hero.x = 150
	game.enemies[0].x = 125
	game.enemies[1].x = 236
	var hp_before: int = game.enemies[0].hp
	var far_hp: int = game.enemies[1].hp
	game.perform("attack")
	game._simulate(.21)
	assert(game.enemies[0].hp == hp_before and game.enemies[1].hp == far_hp)
	game._simulate(.7)
	game.enemies[1].x = 180
	game.enemies[1].hp = 1
	game.loot = game.Loot.new(2)
	game.perform("attack")
	assert(game.combo == 1)
	game._simulate(.21)
	assert(game.drops.size() == 1 and game.drops[0].weapon == Weapons.DAGGERS)
	print("Combat passed")
	quit()
