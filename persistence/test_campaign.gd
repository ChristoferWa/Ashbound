extends SceneTree

const Scene = preload("campaign.tscn")
var directory := "user://test-campaign-" + Crypto.new().generate_random_bytes(12).hex_encode()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = Scene.instantiate()
	game.save_directory = directory
	root.add_child(game)
	await process_frame
	assert(paused and game.archive.visible)
	game.archive.new_run.emit()
	assert(not paused and game.saves.has_checkpoint())
	var id: String = game.saves.checkpoint.run_id
	var generation: int = game.saves.store.generation
	for i in 12:
		game._simulate(.016)
	assert(game.saves.store.generation == generation)
	game.perform("parry")
	game.hurt_player(12)
	assert(game.saves.run_stats.perfect_parries == 1)
	game.hp = 31
	game.saves.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(game.saves.checkpoint.hp == 100)
	game._open()
	game.archive.statistics()
	game.archive.bestiary()
	game.archive.home()
	assert(game.saves.restore_checkpoint(game, game.saves.checkpoint))
	game._play()
	assert(game.hp == 100)
	for enemy in game.enemies:
		enemy.hp = 0
	game._simulate(.016)
	assert(game.saves.checkpoint.cleared)
	var target: int = game.campaign.routes().front()
	game._travel(target)
	assert(game.saves.checkpoint.current == target)
	for enemy in game.enemies:
		enemy.hp = 0
	game._simulate(.016)
	game.field.run.gold = 500
	game.field.run.stock("shop", 1)
	paused = true
	assert(game.field.run.buy("shop", 1))
	await process_frame
	await process_frame
	assert(game.saves.checkpoint.economy.bag.size() == 1)
	# Cold start with a fresh scene and service. Restore via the public UI action.
	var expected_gold: int = game.field.run.gold
	game.free()
	game = Scene.instantiate()
	game.save_directory = directory
	root.add_child(game)
	assert(game.archive.visible and game.saves.checkpoint.run_id == id)
	game.archive.continue_run.emit()
	assert(game.playing and not paused and game.campaign.current == target)
	assert(game.cleared() and game.field.run.gold == expected_gold)
	assert(not game.field.run.buy("shop", 1))
	assert(game.field.run.bag.size() == 1)
	game.reward_for = func(_outcome, _stats): return 9
	game.hp = 0
	game._simulate(.016)
	assert(not game.saves.has_checkpoint())
	assert(game.saves.load_profile() and game.saves.profile.ash_shards == 9)
	assert(not game.saves.settle(id, "death", 9))
	game._open()
	game.archive.new_run.emit()
	game._open()
	game.archive._confirm()
	assert(game.saves.has_checkpoint())
	game.archive._abandon()
	assert(not game.saves.has_checkpoint() and not game.playing)
	game.archive.new_run.emit()
	game.boss_reward_for = func(_room, _biome): return 2
	var rooms := 0
	while not game.won and rooms < 32:
		rooms += 1
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(.016)
		if not game.won:
			assert(game.saves.checkpoint.cleared)
			game._travel(game.campaign.routes().front())
			assert(game.saves.checkpoint.current == game.campaign.current)
	assert(game.won and not game.saves.has_checkpoint())
	assert(game.saves.load_profile() and game.saves.profile.statistics.completed_runs == 1)
	assert(game.saves.profile.ash_shards == 26 and game.saves.profile.statistics.deepest_biome == 4)
	for name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(name))
	DirAccess.remove_absolute(directory)
	print("PASS campaign lifecycle, pause, merchant, death and confirmation")
	quit()
