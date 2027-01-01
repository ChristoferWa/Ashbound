extends SceneTree

# Run this inside a checkout of an old release, never the current tree. It
# plays through that release's own router and services to write a real save.
#   godot --headless --path <old checkout> -s make_fixture.gd -- <out dir> <label>

func _initialize() -> void:
	run.call_deferred()

func need(ok: bool, what: String) -> void:
	if not ok:
		push_error("FIXTURE FAILED: " + what)
		quit(1)

func export_save(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var bytes := FileAccess.get_file_as_bytes("user://ashbound/save")
	need(bytes.size() > 32, "save exists")
	var file := FileAccess.open(args[0].path_join(args[1] + "-" + name + ".save"), FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func run() -> void:
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await process_frame
	var account = router.account
	var relics = router.relics
	# 50 kills unlock the Shade, 511 shards pay for the purchases below.
	router.saves.profile.statistics.enemies_defeated = 50
	need(router.saves.select_character("shade"), "character")
	need(account.grant_reward("fixture", "setup", 511), "shards")
	for id in ["healing_flask_1", "weapon_discovery", "relic_slot_1", "relic_slot_2"]:
		need(router.adapter.perform("", id) == "Saved", id)
	router.adapter.snapshot() # The refuge UI syncs relic capacity here.
	for id in ["iron_oath", "echo_blade"]:
		need(router.adapter.perform("", "relic/" + id) == "Saved", "buy " + id)
		need(router.adapter.perform("", "relic/" + id) == "Saved", "equip " + id)
	export_save("profile")
	router._open_campaign(false)
	var game = router.current
	game.set_physics_process(false)
	need(game.playing, "campaign")
	game.start_run(80090)
	need(router.saves.settle(router.saves.checkpoint.run_id, "abandon", 0), "reseed")
	need(router.saves.begin_run(game), "begin seeded run")
	for step in 9:
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(0.016)
		if step == 4:
			game.field.run.gold = 83
			game.field.run.materials["ore"] = 7
			need(game.gear.collect(load("res://items/loot.gd").catalog[4].duplicate(true)), "pack")
		# Bank discovered passages through all three receipts (0.9.0 onwards).
		if game.campaign.get("exploration") != null:
			var site: Dictionary = load("res://exploration/rules.gd").describe(game.campaign, game.campaign.current)
			if not site.is_empty():
				for state in ["found", "spent", "claimed"]:
					game.campaign.exploration[site.id] = state
					need(router.saves.capture_checkpoint(game), "receipt " + state)
		game.hp = 71
		game._travel(game.campaign.routes().back())
	game.ability.cooldown = 1.5
	need(router.saves.capture_checkpoint(game), "capture")
	need(router.saves.has_checkpoint() and router.saves.checkpoint.history.size() == 10, "ten rooms deep")
	export_save("run")
	print("FIXTURE ", OS.get_cmdline_user_args()[1], " balance=", account.balance(), " biome=", game.biome, " room=", game.campaign.room().room_id)
	quit()
