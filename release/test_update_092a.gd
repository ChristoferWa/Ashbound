extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	router._open_campaign(false)
	var game = router.current
	var field = game.field
	game.traversal.enabled = false
	game.platforms.assign([Rect2(120,190,140,12)])
	var foe := {x=180.0, y=190.0, floor_y=300.0}
	check(game.reward_point(foe) == Vector2(180,190), "ledge")
	check(game.reward_point({x=180.0,y=140.0}) == Vector2(180,190), "airborne")
	check(game.reward_point({x=180.0,y=300.0}) == Vector2(180,300), "under ledge")
	preload("res://items/drop_location.gd").spawn(game, foe)
	for enemy in game.enemies:
		enemy.hp = 0
	game._simulate(0.016)
	check(router.saves.checkpoint.drops[0].y == 190.0, "saved gear height")
	var old: Dictionary = router.saves.checkpoint.duplicate(true)
	var generation: int = router.saves.store.generation
	router.show_refuge()
	var hub = router.current
	hub.hero.x = hub.Hall.STATIONS[4]
	hub.talk()
	hub.select("start")
	check(hub.active == "replace", "explicit confirmation required")
	router.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(hub.active == "gatekeeper", "Back cancels")
	hub.select("start")
	hub.select("cancel")
	check(router.saves.checkpoint == old and router.saves.store.generation == generation, "cancel keeps save intact")
	hub.select("resume")
	await process_frame
	await process_frame
	game = router.current
	check(game.drops[0].y == 190.0, "restored gear height")
	router.show_refuge()
	hub = router.current
	hub.hero.x = hub.Hall.STATIONS[4]
	hub.talk()
	hub.select("start")
	hub.select("replace")
	await process_frame
	await process_frame
	game = router.current
	check(game.playing and router.saves.checkpoint.run_id != old.run_id, "new checkpoint")
	check(router.saves.profile.settled.get(old.run_id) == "abandon", "old run settled")
	field = game.field
	field.enter("reward-test", 1, [{id="supply",kind="chest",point=game.hero}])
	var loot = field.run._chests[["reward-test","supply"]].loot
	loot.item = game.gear.current(0).duplicate(true)
	loot.item.rarity = 3
	field._interact()
	check(field._opening > 0 and field._receipts.is_empty(), "open without false pickups")
	var nearby = field.run.nearby(field._room, game.hero)
	for id in nearby:
		field._collect(nearby[id], {owner=field, id=id})
	check(field._receipts.size() == 2 and field.run.bag.is_empty(), "automatic gold and ore only")
	field._interact()
	check(field._receipts.size() == 3 and field._receipts.back().text == "+ " + loot.item.label(), "manual gear label")
	check(field._receipts.back().ink == field.Accents.COLORS[3], "rarity")
	check(field.run.gold == loot.gold and field.run.materials.ore == loot.ore, "amounts")
	field.enter("next", 1, [])
	check(field._receipts.is_empty() and field._opening == 0, "room cleanup")
	router.free()
	print("Update 0.9.2a failures: ", failures)
	quit(int(failures > 0))
