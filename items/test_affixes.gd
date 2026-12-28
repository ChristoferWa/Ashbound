extends SceneTree

const Loot = preload("res://items/loot.gd")
const Item = preload("res://items/item.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = preload("res://inventory/run.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var effects = game.effects
	var gear = game.gear
	var target = game.enemies[0]
	var other = game.enemies[1]
	target.x = 100
	target.hp = 150
	other.x = 190
	var blade := Loot.make_item(Loot.catalog[0], Item.Tier.EPIC, true)
	var shield := Loot.make_item(Loot.catalog[6], Item.Tier.RARE, true)
	blade.affixes.assign(["fury","poison"])
	shield.affixes.assign(["fury"])
	gear.equip(blade)
	gear.equip(shield)
	var speed := blade.stat("speed")
	for i in 50:
		assert(is_equal_approx(gear.stats(35).speed, speed * 1.15))
		assert(gear.stats(36).speed == speed)
	game.hp = 35
	game.perform("attack")
	assert(game.attack_duration < .49)
	game._simulate(.21)
	assert(target.statuses.has("poison"))
	var initial: int = target.hp
	effects.tick_status_effects(game, 5.5)
	assert(target.hp == initial - 10 and target.statuses.is_empty())
	blade.affixes.assign(["fire","bleed"])
	for i in 5:
		effects.on_hit(game, target)
	effects.tick_status_effects(game, .5)
	assert(target.hp == initial - 12)
	effects.tick_status_effects(game, 1)
	assert(target.hp == initial - 25 and target.statuses.is_empty())
	var storm := Loot.make_item(Loot.catalog[3], Item.Tier.LEGENDARY, false)
	gear.equip(storm)
	other.hp = 20
	effects.on_hit(game, target)
	effects.on_hit(game, target)
	assert(other.hp == 16)
	gear.equip(Loot.make_item(Loot.catalog[6], Item.Tier.LEGENDARY, true))
	game.parry = .1
	game.hurt_player(12)
	assert(game.hp == 35 and effects.charged and effects.riposte == 2)
	assert(is_equal_approx(gear.stats(game.hp, effects.riposte).damage, storm.stat("damage") * 1.2))
	effects.on_hit(game, target)
	assert(other.hp == 8 and not effects.charged)
	effects.tick_status_effects(game, 3)
	assert(game.hp == 41 and effects.riposte == 0)
	effects.on_parry(game)
	gear.equip(Loot.make_item(Loot.catalog[0], Item.Tier.LEGENDARY, true))
	assert(not effects.charged and effects.riposte == 0 and effects.recovery == 0)
	shield.affixes.assign(["harvest"])
	gear.equip(shield)
	target.hp = 2
	effects.on_hit(game, target)
	effects.tick_status_effects(game, .5)
	assert(target.hp == 0 and game.hp == 45 and other.statuses.has("fire"))
	effects.on_kill(game, target)
	assert(game.hp == 45 and game.drops.size() == 1)
	game.hp = 50
	other.hp = 0
	effects.on_kill(game, other)
	assert(game.hp == 50 and game.drops.size() == 2)
	game.reset_game()
	game.enemies[0].x = game.hero.x + 5
	game.enemies[0].hp = 1
	game.perform("attack")
	game._simulate(.21)
	assert(game.drops.size() == 1 and game.enemies[0].rewarded)
	print("PASS affixes, status timing, parry and kill rewards")
	quit()
