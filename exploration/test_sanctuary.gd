extends SceneTree

# Use the release path with a private save directory.
class TestRouter extends "res://release/router.gd":
	func _ready() -> void:
		saves = Save.new("user://secret-return-" + Crypto.new().generate_random_bytes(12).hex_encode())
		saves.progression = account
		saves.relics = relics
		add_child(saves)
		assert(saves.load_profile())
		adapter = Adapter.new(account,relics,saves)
		show_refuge()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var router := TestRouter.new()
	root.add_child(router)
	await process_frame
	router._open_campaign(false)
	var game = router.current
	# Both possible placement depths are reachable through any lane.
	while game.chamber.site.is_empty():
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(.016)
		game._travel(game.campaign.routes().front())
	for enemy in game.enemies:
		enemy.hp = 0
	game._simulate(.016)
	var c = game.chamber
	game.hero = Vector2(c.site.x,230 if c.site.clue == 2 else 300)
	game.attack_time = .1
	c.tick(.02)
	c.tick(2)
	c.begin()
	assert(c.active)
	var snapshot := router.saves.checkpoint.duplicate(true)
	router.show_refuge()
	router.open_training()
	await process_frame
	assert(not router.current.get("chamber"))
	assert(router.saves.checkpoint == snapshot)
	router.show_refuge()
	router._open_campaign(true)
	assert(router.current.chamber.state() == "spent")
	assert(not router.current.chamber.claim())
	assert(router.current.field.run.gold == snapshot.economy.gold)
	assert(router.saves.profile.statistics.secrets_found == 1)
	print("PASS sanctuary, training and interrupted trial isolation")
	quit()
