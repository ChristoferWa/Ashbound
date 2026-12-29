extends SceneTree
const GameScene = preload("res://main.tscn")

const Catalog = preload("res://arsenal/catalog.gd")
const Art = preload("res://arsenal/art.gd")
const Loot = preload("res://items/loot.gd")
const Item = preload("res://items/item.gd")
const Weapons = preload("res://combat/weapons.gd")
const Armory = preload("res://visuals/armory.gd")
const Rewards = preload("res://encounters/rewards.gd")
const FULL := {weapon_discovery=true, advanced_arsenal=true}

func _initialize():
	run.call_deferred()

func run():
	if not pools() or not attacks() or not await integration():
		quit(1)
		return
	print("PASS arsenal filters, gates, timing, hit geometry, sprites, shields and swaps")
	quit()

func pools() -> bool:
	var original := ["greatsword","longsword","daggers","spear","warhammer","axe","shield"]
	assert(Loot.catalog.size() == original.size())
	for i in original.size():
		var old = Loot.catalog[i]
		assert(old.visual_id == original[i])
		assert(Catalog.by_id(Loot.catalog, old.visual_id).label() == old.label())
		if i < 6:
			assert(Weapons.NAMES[i] == old.title and Art.texture(i) == Armory.WEAPONS[i])
	assert(Armory.WEAPONS[6].resource_path.ends_with("/rust.png"))
	assert(Art.texture(6).resource_path.ends_with("/rapier.png"))
	assert(Catalog.extend(Loot.catalog, {}) == Loot.catalog)
	assert(Catalog.extend(Loot.catalog, {weapon_discovery=true}).size() == 11)
	assert(Catalog.extend(Loot.catalog, {advanced_arsenal=true}).size() == 12)
	var one := Catalog.extend(Loot.catalog, {discoveries=["flail","flail","invalid"]})
	assert(one.size() == 8 and one.back().visual_id == &"flail")
	assert(Catalog.extend(Loot.catalog, FULL).size() == 16)
	var expected := [[8000,2000,0,0,0],[6200,3200,600,0,0],[5000,3500,1350,150,0],[4500,3500,1750,240,10]]
	var base := Loot.new(731)
	var expanded := Loot.new(731,FULL)
	var replay := Loot.new(731,FULL)
	var seen := {}
	for row in 4:
		var counts := [0,0,0,0,0]
		for ticket in 10000:
			counts[Loot.tier_for(row+1,ticket)] += 1
		assert(counts == expected[row])
		for i in 500:
			var a := base.roll(row+1)
			var b := expanded.roll(row+1)
			var c := replay.roll(row+1)
			assert(a.rarity == b.rarity and a.visual_id in original)
			assert(b.label() == c.label() and b.affixes == c.affixes)
			seen[b.visual_id] = true
	assert(seen.size() == 16)
	var merchant_seen := {}
	var chest_seen := {}
	for seed_value in 100:
		var old := Rewards.stock(seed_value,"forge",4)
		var stock := Rewards.stock(seed_value,"forge",4,FULL)
		for index in 3:
			assert(stock[index].item.rarity == old[index].item.rarity)
			merchant_seen[stock[index].item.visual_id] = true
		var cache := Rewards.treasure(seed_value,"vault",1,true,FULL)
		assert(cache.item.rarity <= Item.Tier.UNCOMMON)
		chest_seen[cache.item.visual_id] = true
	assert(merchant_seen.size() > 7 and chest_seen.size() > 7)
	return true

func attacks() -> bool:
	var game = GameScene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for id in 12:
		game.start_run(101)
		game.enemies.clear()
		for i in 3:
			game.spawn(350+i*100,0)
		var base = Loot.catalog[id] if id < 6 else Catalog.EXTRA[id-6]
		assert(Weapons.NAMES[id] == base.title)
		assert(game.gear.collect(base.duplicate(true)))
		assert(game.gear.equip_carried(game.gear.carried()[0]))
		assert(game.equipped == id and game.weapon == id)
		if id >= 6:
			assert(Art.texture(id).resource_path.ends_with("/%s.png" % base.visual_id))
		var total := 0.0
		var damage := 0.0
		var opener: Vector4 = Weapons.CHAINS[id][0]
		for index in Weapons.CHAINS[id].size():
			game.perform("attack")
			var step := Weapons.step(id,index,false)
			var factor: float = 1.0 / (base.speed * (opener.x + opener.y))
			assert(game.pending_hit and game.combo == index+1)
			assert(is_equal_approx(game.move.x,step.x*factor))
			assert(is_equal_approx(game.move.y,step.y*factor))
			assert(is_equal_approx(game.attack_duration,game.move.x+game.move.y))
			assert(game.move.z == step.z + base.reach - opener.z)
			damage += game.move.w
			total += game.attack_duration
			game.attack_time = 0
			game.pending_hit = false
		print("%s   %.2f DPS" % [base.title, damage/total])
		if id >= 6:
			assert(damage/total > 50 and damage/total < 71)
		game.jumps = 1
		game.perform("attack")
		assert(game.aerial and game.move.x < 1.0/base.speed and game.move.w > base.damage)
		game._clear_actions()
		game.guarding = true
		game.perform("attack")
		assert(game.plunging)
		game.jumps = 0
		game.velocity = Vector2.ZERO
		game.enemies[0].x = game.hero.x-20
		var health: int = game.enemies[0].hp
		game._simulate(.001)
		assert(not game.plunging and game.enemies[0].hp == health-34)
		if id >= 6:
			assert(contact(game,id))
	game.free()
	return true

func contact(game, id: int) -> bool:
	game._clear_actions()
	game.freeze = 0
	game.hero = Vector2(400,game.GROUND)
	game.facing = -1
	game.perform("attack")
	var windup: float = game.move.x
	for enemy in game.enemies:
		enemy.hp = 500
		enemy.hurt = 2.0
	game.enemies[0].x = 400 - game.move.z + 1
	game.enemies[1].x = 400 + (32 if id == Weapons.SCYTHE else 5)
	game.enemies[2].x = 400 - game.move.z - 10
	game._simulate(windup - .001)
	assert(game.enemies[0].hp == 500 and game.pending_hit)
	game._simulate(.002)
	assert(not game.pending_hit and game.enemies[0].hp == 500-game.move.w)
	assert(game.enemies[2].hp == 500)
	if id == Weapons.RAPIER:
		assert(game.enemies[1].hp == 500 and game.enemies[0].hurt < .08)
	elif id == Weapons.SCYTHE:
		assert(game.enemies[1].hp < 500)
	elif id == Weapons.HALBERD:
		assert(game.enemies[1].hp == 500-roundi(game.move.w*.60))
	game.player_visual.sync_from_game(game)
	assert(game.player_visual.body.frame == 2)
	assert(game.player_visual.weapon_visual.weapon == id)
	assert(game.player_visual.get_node("Facing").transform.x.x == -1)
	game.perform("dodge")
	assert(game.dodge_time == 0)
	return true

func integration() -> bool:
	var game = GameScene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var mobile = game.get_node("Mobile")
	var economy = game.field.run
	var old_stock = economy.stock("past",1)
	var snapshot := {discoveries=[]}
	game.set_progression(snapshot)
	snapshot.discoveries.append("tower")
	assert(game.progression.discoveries.is_empty())
	mobile.pause_game()
	game.inventory_ui.open()
	var smith = game.inventory_ui.get_node("Blacksmith")
	smith.open()
	smith.discover(0)
	assert(game.progression.discoveries.is_empty())
	economy.materials.ore = 9
	smith.open()
	smith.discover(0)
	smith.discover(0)
	assert(economy.materials.ore == 6 and game.progression.discoveries == ["rapier"])
	assert(game.gear.carried().is_empty() and game.weapon == 0)
	assert(economy.progression == game.progression)
	assert(economy.stock("past",1)[0].item.label() == old_stock[0].item.label())
	game.inventory_ui.close()
	mobile.resume()
	game.start_run(45)
	assert(game.progression.discoveries == ["rapier"])
	assert(game.field.run.progression == game.progression)
	for i in 3:
		var shield = Catalog.EXTRA[i+6].duplicate(true)
		assert(shield.block == [12,25,35][i] and shield.mobility == [0,-9,-19][i])
		game.gear.equip(shield)
		assert(game.shield_id == i+2)
		assert(Art.shield(game.shield_id).resource_path.ends_with("/%s.png" % shield.visual_id))
		game.invulnerable = 0
		game.guarding = false
		game.player_visual.sync_from_game(game)
		assert(game.get_node("PlayerVisual/Facing/Carry").shield == i+2)
		game.cooldown = 0
		game.perform("parry")
		assert(game.cooldown == [.46,.75,.96][i])
		game.parry = 0
		game.hp = 100
		game.invulnerable = 0
		game.hurt_player(100)
		assert(game.hp == int(shield.block))
		game.player_visual.sync_from_game(game)
		await process_frame
	for i in 6:
		game.gear.equip(Loot.make_item(Catalog.EXTRA[i], Item.Tier.LEGENDARY,true))
		game._clear_actions()
		game.hp = 100
		game.invulnerable = 0
		game.perform("attack")
		game.player_visual.sync_from_game(game)
		assert(game.weapon == i+6 and game.rarity == 4)
		await process_frame
	# A relocated attack control must still reach the same action without adding a skill.
	var actions: Array = mobile.layout.entries.keys()
	mobile.layout.entries.attack.center = Vector2(.51,.43)
	var circle: Vector3 = mobile.layout.circle("attack",mobile.area)
	game._clear_actions()
	game.gear.equip(Catalog.EXTRA[0].duplicate(true))
	for down in [true,false]:
		var tap := InputEventScreenTouch.new()
		tap.position = Vector2(circle.x,circle.y)
		tap.pressed = down
		root.push_input(tap,true)
	assert(game.pending_hit and game.equipped == Weapons.RAPIER)
	assert(mobile.layout.entries.keys() == actions)
	game.enemies.clear()
	game.visuals.clear()
	var foe = game.Registry.spawn(game,game.hero.x+50,10)
	game.visuals[0] = game.MonsterArt.new(10,"skeleton")
	foe.brain.tick(game,foe,.01)
	assert(not foe.brain.zones.is_empty() and not game.visuals[0].clips.is_empty())
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(game.visuals[0].previous in ["attack","attack_1"])
	game.free()
	await process_frame
	return true
