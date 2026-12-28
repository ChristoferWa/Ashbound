extends SceneTree

const PLAYER := preload("res://visuals/player_visual.tscn")
const COUNTS := { "idle": 4, "run": 6, "jump": 2, "fall": 2, "attack": 5, "dodge": 1, "hurt": 1, "death": 1 }


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var index := 0
	for state in COUNTS:
		var player = PLAYER.instantiate()
		root.add_child(player)
		var feet := Vector2(80 + index % 4 * 160, 120 if index < 4 else 280)
		var body: AnimatedSprite2D = player.body
		var frames := body.sprite_frames
		assert(frames.get_frame_count(state) == COUNTS[state])
		for i in COUNTS[state]:
			assert(frames.get_frame_texture(state, i).get_size() == Vector2(100, 59))
		player.present(feet, -1, "death")
		player.present(feet, 1, state, 0.5)
		assert(body.animation == state and player.get_node("Facing").scale.x == 1)
		assert(player.weapon_visual.visible == (state == "attack"))
		if state == "attack":
			for weapon in 3:
				player.present(feet, 1, state, 1.0, weapon)
				assert(body.frame == 4 and player.weapon_visual.radius == [72, 52, 34][weapon])
			player.present(feet, 1, state, 0.5)
			assert(body.frame == 2)
		if state == "idle":
			body.frame = 2
			player.present(feet, 1, state)
			assert(body.frame == 2 and body.rotation == 0)
		var label := Label.new()
		label.text = state
		label.position = feet + Vector2(-22, 16)
		root.add_child(label)
		index += 1
	check_adapter()
	print("Player visual checks passed")
	if DisplayServer.get_name() == "headless":
		quit()


func check_adapter() -> void:
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	var player = PLAYER.instantiate()
	game.add_child(player)
	game.facing = -1
	game.camera_x = 20
	player.sync_from_game(game)
	assert(player.position == game.hero - Vector2(20, 0))
	assert(player.get_node("Facing").scale.x == -1)
	game.velocity.x = 100
	player.sync_from_game(game)
	assert(player.body.animation == &"run")
	game.velocity.y = -10
	player.sync_from_game(game)
	assert(player.body.animation == &"jump")
	game.velocity.y = 10
	player.sync_from_game(game)
	assert(player.body.animation == &"fall")
	game.perform("attack")
	player.sync_from_game(game)
	assert(player.body.animation == &"attack" and player.body.frame == 0)
	game.hurt_player(10)
	player.sync_from_game(game)
	assert(player.body.animation == &"hurt")
	game.dodge_time = 0.1
	player.sync_from_game(game)
	assert(player.body.animation == &"dodge")
	game.hp = 0
	player.sync_from_game(game)
	assert(player.body.animation == &"death")
	game.free()
