extends SceneTree

const Scene = preload("res://main.tscn")
var game
var fx
var a: Dictionary
var b: Dictionary
var c: Dictionary
var d: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _setup(weapon: Array, shield: Array = []) -> void:
	game.start_run(84)
	game.hero.x = 100
	game.enemies.clear()
	game.visuals.clear()
	for x in [110, 125, 140, 155]:
		game.Registry.spawn(game, x, 0)
		game.enemies.back().hp = 100
		game.enemies.back().max_hp = 100
	a = game.enemies[0]
	b = game.enemies[1]
	c = game.enemies[2]
	d = game.enemies[3]
	game.gear.current(0).affixes.assign(weapon)
	game.gear.current(1).affixes.assign(shield)
	fx = game.effects


func _damage(value := 100, slam := false) -> int:
	return fx.build.impact(game.gear.active_effects(), a, value, game.hp, slam)


func _fire() -> void:
	_setup(["fire", "scorching"], ["heatwave", "combustion"])
	assert(_damage() == 100)
	fx.on_hit(game, a)
	assert(_damage() == 108 and b.hp == 97)
	fx.on_hit(game, a)
	assert(b.hp == 97)
	fx.tick_status_effects(game, 1.5)
	assert(_damage() == 100 and a.hp == 94)
	fx.on_hit(game, a)
	b.hp = 5
	fx.on_hit(game, b)
	a.hp = 0
	fx.on_kill(game, a)
	fx.on_kill(game, a)
	assert(b.hp == 0 and c.hp == 95 and d.hp == 100)
	assert(game.drops.size() == 2)
	_setup(["ember_strike"])
	for i in 2:
		fx.on_hit(game, a)
	assert(not a.has("statuses"))
	fx.on_hit(game, a)
	assert(a.statuses.fire.ticks == 4)
	fx.on_hit(game, a)
	fx.tick_status_effects(game, 4)
	assert(fx.build.embers == 0 and a.hp == 92)


func _poison() -> void:
	_setup(["toxic_edge", "corrosion"], ["virulent", "venom_harvest"])
	game.hp = 40
	fx.on_hit(game, a)
	assert(_damage() == 107)
	fx.tick_status_effects(game, .8)
	assert(a.hp == 98)
	a.hp = 2
	b.hp = 6
	fx.tick_status_effects(game, .8)
	assert(game.hp == 43 and b.statuses.poison.ticks == 3)
	fx.tick_status_effects(game, 3.1)
	assert(b.hp == 0 and not c.has("statuses") and game.hp == 43)
	assert(game.drops.size() == 2)
	fx.on_hit(game, c)
	c.hp = 0
	fx.on_kill(game, c)
	assert(game.hp == 43)
	fx.tick_status_effects(game, 3)
	fx.on_hit(game, d)
	d.hp = 0
	fx.on_kill(game, d)
	assert(game.hp == 46)


func _frost() -> void:
	_setup(["chilling", "shatter"], ["winters_grasp"])
	fx.on_hit(game, a)
	assert(a.has("chill") and b.has("chill") and c.has("chill") and not d.has("chill"))
	assert(_damage() == 115 and _damage() == 100)
	fx.on_hit(game, a)
	assert(not a.has("chill"))
	fx.tick_status_effects(game, 2.5)
	fx.on_hit(game, a)
	assert(a.has("chill") and not b.has("chill"))
	_setup([], ["frozen_guard"])
	game.perform("parry")
	game.hurt_player(10)
	assert(a.has("chill") and not d.has("chill"))
	a.x = 400
	d.x = 400
	game.freeze = 0
	game._simulate(.1)
	assert(is_equal_approx(400.0 - a.x, (400.0 - d.x) * .8))
	fx.tick_status_effects(game, 1.5)
	assert(not a.has("chill"))


func _lightning() -> void:
	_setup(["static_charge", "stormbound"], ["thunder_guard", "conductive"])
	fx.on_parry(game)
	fx.on_parry(game)
	assert(a.hp == 96 and b.hp == 96 and c.hp == 100)
	for i in 3:
		fx.on_hit(game, a)
	assert(a.hp == 91 and b.hp == 89 and c.hp == 95 and d.hp == 100)
	for i in 3:
		fx.on_hit(game, a)
	assert(a.hp == 86 and b.hp == 89 and c.hp == 95)
	fx.on_hit(game, a)
	fx.tick_status_effects(game, 3.1)
	assert(fx.build.charges == 0 and not a.has("shocked"))
	fx.on_parry(game)
	assert(a.hp == 82)
	# A wide swing connects with four enemies but generates one charge.
	_setup(["static_charge", "stormbound"])
	game.perform("attack")
	game._simulate(.21)
	assert(fx.build.charges == 1 and d.hp < 100)


func _physical() -> void:
	_setup(["executioners_edge", "bloodsteel"], ["momentum", "counterforce"])
	game.hp = 25
	assert(_damage() == 110)
	a.hp = 30
	assert(_damage() == 120)
	game.hp = 26
	assert(_damage() == 112)
	fx.on_parry(game)
	assert(_damage(100, true) == 112)
	assert(_damage() == 117 and _damage() == 112)
	game.cooldown = .5
	game.perform("dodge")
	assert(fx.build.speed_factor() == 1.0)
	game.cooldown = 0
	game.perform("dodge")
	assert(fx.build.speed_factor() == 1.08)
	fx.tick_status_effects(game, 1.5)
	assert(fx.build.speed_factor() == 1.0)
	fx.build.dodge(game.gear.active_effects())
	assert(fx.build.speed_factor() == 1.0)
	fx.on_parry(game)
	fx.clear_buffs()
	assert(_damage() == 112 and not fx.build.ready("dodge_lock"))


func _relics() -> void:
	_setup(["fire", "scorching"], ["static_charge", "stormbound"])
	var relics := preload("res://relics/service.gd").new()
	var adapter = preload("res://relics/adapter.gd")
	var ids := ["ember_heart", "thunder_rune"]
	assert(relics.import_state({"version": 1, "owned": ids}))
	assert(relics.sync_progression({"relic_slot_1": true, "relic_slot_2": true}))
	assert(relics.begin_run(ids, 77))
	var index = adapter.index_room("test", game.enemies)
	fx.on_hit(game, a)
	fx.on_hit(game, a)
	var impact = adapter.impact(index, "test/0", game.hp)
	assert(impact.burning and _damage() == 108)
	impact.damage = roundi(relics.modify_attack({"damage": _damage()}, impact).damage)
	assert(impact.damage == 119)
	var receipt = relics.commit_hit(impact)
	fx.on_hit(game, a)
	assert(b.hp == 95 and c.hp == 95 and fx.build.charges == 0)
	var contact = adapter.connected(index, receipt, impact.damage, "test/1")
	adapter.apply_secondary(index, relics.on_hit(contact))
	assert(b.hp == 90 and c.hp == 95 and not b.has("statuses"))
	assert(fx.build.charges == 0 and relics.on_hit(contact).is_empty())


func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	_fire()
	_poison()
	_frost()
	_lightning()
	_physical()
	_relics()
	print("PASS fire, poison, frost, lightning, physical, guard, charge and proc limits")
	quit()
