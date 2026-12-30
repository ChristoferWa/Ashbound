extends SceneTree

const Rules = preload("rules.gd")
const Scene = preload("res://persistence/campaign.tscn")
const Service = preload("res://persistence/save_service.gd")
const World = preload("res://world/run.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var rolls := 0
	for i in 4096:
		var depth := 1 + i % 4
		var site := Rules.register(i,1,"test",8,depth)
		assert(site == Rules.register(i,1,"test",1,depth))
		var a := Rules.reward(site,false)
		var b := Rules.reward(site,false)
		assert(a.gold == b.gold and a.ward == b.ward)
		if a.item:
			rolls += 1
			assert(site.kind in [3,4] and b.item.title == a.item.title)
			assert(a.item.rarity == b.item.rarity and a.item.rarity <= depth)
		else:
			assert(not b.item)
	assert(rolls > 200)
	for name in Rules.BIOMES:
		assert(Rules.register(7,1,"hall",name,1) == Rules.register(7,1,"hall",Rules.BIOMES[name],1))
	for clue in 4:
		var door := {x=550,clue=clue}
		assert(not Rules.discovered(door,Vector2(70,300),true))
		assert(Rules.discovered(door,Vector2(550,230 if clue == 2 else 300),true))
	var seeds := {}
	var rng := RandomNumberGenerator.new()
	for i in 120:
		rng.seed = i
		var world := World.new(rng.randi())
		var entry := Rules.describe(world,world.graph[0].next.front())
		if entry:
			seeds[entry.kind] = i
		if seeds.size() == 7:
			break
	assert(seeds.size() == 7)
	for i in 10:
		var game = Scene.instantiate()
		game.save_directory = "user://explore-" + Crypto.new().generate_random_bytes(10).hex_encode()
		root.add_child(game)
		await process_frame
		game._seeds.seed = seeds[i%7]
		game.archive.new_run.emit()
		# The shared gatehouse is not an exploration chamber.
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(.016)
		game._travel(game.campaign.routes().front())
		var c = game.chamber
		var service = game.saves
		var id: String = service.checkpoint.run_id
		assert(c.site.kind == i%7)
		var old: Dictionary = service.checkpoint.duplicate(true)
		old.erase("exploration")
		assert(Service.Checkpoint.prepare(old))
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(.016)
		game.hero = Vector2(c.site.x,235 if c.site.clue == 2 else 300)
		game.attack_time = .2
		c.tick(.02)
		c.tick(2)
		assert(c.state() == "found")
		c.enter.pressed.emit()
		assert(c.active and c.state() == "spent")
		assert(not c.claim())
		var gold: int = game.field.run.gold
		if i == 7:
			game.hp = 0
			game._simulate(.016)
			assert(service.profile.settled[id] == "death")
		elif i == 8:
			assert(service.clear_checkpoint() and service.profile.settled[id] == "abandon")
		elif i == 9:
			assert(service.restore_checkpoint(game,service.checkpoint))
			assert(not c.active and c.state() == "spent")
		else:
			game._simulate(.016)
			if i == 2:
				game.hero = Vector2(220,300)
				c.tick(.01)
				assert(game.hero.x == 90)
			for j in 6:
				if not c.active:
					break
				if i == 2:
					c.clock = 2.4 - c.step * .65
					var p: Rect2 = game.platforms[c.step]
					game.hero = Vector2(p.get_center().x,p.position.y)
				elif i == 5 and c.step < 3:
					game.hero.x = c.RUNES[c.step]
				elif i == 6:
					game.hero.x = 475
				for enemy in game.enemies:
					enemy.hp = 0
				game._simulate(.016)
			assert(c.state() == "claimed" and not c.claim())
			assert(game.field.run.gold == gold + Rules.reward(c.site,true).gold)
			assert(service.profile.claims.has(id+"/"+c.site.id))
			assert(not service.claim_reward(id,c.site.id,1))
			var saved: Dictionary = service.checkpoint.duplicate(true)
			game.campaign.exploration.clear()
			assert(not service.capture_checkpoint(game) and service.checkpoint == saved)
			assert(service.load_profile() and service.restore_checkpoint(game,service.checkpoint))
			assert(c.state() == "claimed" and not c.claim() and game.field.run.gold == saved.economy.gold)
			assert(service.profile.statistics.secrets_found == 1)
		if i >= 7:
			assert(service.profile.claims.is_empty() and game.field.run.gold == gold)
		game.free()
		paused = false
	print("PASS 4096 deterministic prizes, seven chambers, interruption, settlement, receipts and restore")
	quit()
