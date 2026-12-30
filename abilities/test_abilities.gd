extends SceneTree

const Controller = preload("controller.gd")
const Catalog = preload("catalog.gd")
const Scene = preload("res://persistence/campaign.tscn")
const Registry = preload("res://enemies/expansion/registry.gd")
var failures := 0
var game
var directory := "user://ability-tests-" + Crypto.new().generate_random_bytes(8).hex_encode()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func setup(owner: String, id: String) -> Controller:
	game.ability = Controller.new()
	var a: Controller = game.ability
	check(a.select(owner, id) and a.begin(), "select " + id)
	game.enemies.clear()
	game.visuals.clear()
	game.hp = 60
	game.hero = Vector2(300,300)
	game.facing = 1
	game.velocity = Vector2.ZERO
	game.freeze = 0
	game._clear_actions()
	for x in [340,380,420,460]:
		Registry.spawn(game,x,0)
	return a

func run() -> void:
	game = Scene.instantiate()
	game.save_directory = directory
	root.add_child(game)
	await process_frame
	game.saves.profile.statistics.enemies_defeated = 50
	check(game.saves.select_character("shade"), "unlock and select Shade")
	game.ability.select("shade","venom_burst")
	game._new_run()
	game.set_physics_process(false)
	var invalid := Controller.new()
	check(not invalid.select("shade","iron_fortress") and not invalid.select("unknown","unknown"), "restriction")
	check(not invalid.begin() and not invalid.activate(game), "empty selection")
	for owner in Catalog.LOADOUTS:
		for id in Catalog.LOADOUTS[owner]:
			var a := setup(owner,id)
			check(not a.select(owner,id), "locked selection")
			check(a.activate(game) and not a.activate(game), "single use " + id)
			var full: float = a.spec.cooldown
			paused = true
			a.update(game, 90)
			check(a.cooldown == full, "pause " + id)
			paused = false
			a.update(game, 0.10)
			var first: Dictionary = game.enemies[0]
			match id:
				"shield_bash":
					check(first.hp == 39 and first.hurt > 0 and first.brain.state == first.brain.State.RECOVER, "stagger")
					check(game.enemies[2].hp == 58, "bash reach")
				"iron_fortress":
					check(a.incoming(10) == 6 and a.incoming(1) == 1, "partial reduction")
				"crushing_strike":
					check(first.hp == 58, "windup")
					a.update(game,0.40)
					check(first.hp == 16 and game.enemies[1].hp == 16, "slam")
				"shadowstep":
					check(game.hero.x == 452, "step past enemy")
				"venom_burst":
					check(first.statuses.has("poison"), "poison")
					game.effects.tick_status_effects(game,6)
					check(first.hp == 39 and first.statuses.is_empty(), "finite poison")
				"fan_of_blades":
					a.update(game,0.3)
					check(a.hits.size() == 3 and first.hp == 43 and game.enemies[3].hp == 58, "bounded blades")
				"flame_wave":
					check(first.statuses.has("fire") and first.hp == 37, "burn")
				"frost_nova":
					check(a.speed_factor(first) == 0.5, "slow")
				"arc_lightning":
					check(first.hp == 32 and game.enemies[2].hp == 44 and game.enemies[3].hp == 58, "three unique arcs")
				"blood_rush":
					game._start_attack()
					var quick: float = game.attack_time
					a.buff = 0
					game._clear_actions()
					game._start_attack()
					check(game.attack_time > quick, "attack speed")
				"soul_cleave":
					check(game.hp == 66 and first.hp == 24, "heal once")
				"last_stand":
					game.move.w = 100
					a.modify_attack(game)
					check(game.move.w == 122, "normal bonus")
					game.hp = 25
					game.move.w = 100
					a.modify_attack(game)
					check(game.move.w == 145, "low health bonus")
			var copy := Controller.new()
			check(copy.restore(a.serialize()) and copy.serialize() == a.serialize(), "roundtrip " + id)
			check(not copy.restore(a.serialize()) and not copy.can_activate(game), "restore lock")
			var bad := a.serialize()
			bad.cooldown = -1
			check(not Controller.valid_state(bad), "negative cooldown")
			bad.cooldown = NAN
			check(not Controller.valid_state(bad), "NaN")
			a.update(game,full)
			check(a.cooldown == 0 and a.buff == 0, "expiration")
	for kind in [3,6,9,12]:
		var nova := setup("ashweaver","frost_nova")
		var boss := Registry.spawn(game,330,kind)
		var hp: int = boss.hp
		nova.activate(game)
		nova.update(game,0.1)
		check(nova.speed_factor(boss) > 0.5 and hp-boss.hp < 14, "boss resistance %d" % kind)
		var bash := setup("vanguard","shield_bash")
		boss = Registry.spawn(game,340,kind)
		bash.activate(game)
		bash.update(game,0.1)
		check(boss.hurt == 0 and boss.brain.state == boss.brain.State.APPROACH, "no boss stagger")
	var step := setup("shade","shadowstep")
	game.hero.x = 1090
	check(step.activate(game) and game.hero.x == 1100, "right wall")
	step = setup("shade","shadowstep")
	game.facing = -1
	game.hero.x = 20
	check(not step.activate(game), "blocked step")
	var cleave := setup("revenant","soul_cleave")
	game.facing = -1
	cleave.activate(game)
	cleave.update(game,0.1)
	check(game.hp == 60 and game.enemies[0].hp == 58, "miss has no heal")
	var lethal := setup("revenant","soul_cleave")
	game.hp = 99
	game.enemies[0].hp = 1
	var drops: int = game.drops.size()
	lethal.activate(game)
	lethal.update(game,0.01)
	lethal.update(game,0.4)
	check(game.hp == 100 and game.drops.size() == drops+1, "one drop and capped heal")
	var interrupted := setup("vanguard","shield_bash")
	var rat := Registry.spawn(game,330,4)
	rat.brain.tick(game,rat,0.01)
	check(not rat.brain.zones.is_empty(), "windup present")
	interrupted.activate(game)
	interrupted.update(game,0.01)
	check(rat.brain.zones.is_empty() and rat.hurt > 0, "interrupt cancels telegraph")
	var stale := setup("vanguard","crushing_strike")
	stale.activate(game)
	game.room += 1
	stale.update(game,0.6)
	game.room -= 1
	check(game.enemies[0].hp == 58 and stale.cooldown > 11, "windup cannot cross rooms")
	var empty := setup("ashweaver","arc_lightning")
	game.hero.x = 800
	check(not empty.activate(game), "no chain target")
	var a := setup("shade","venom_burst")
	game.hp = 0
	check(not a.activate(game), "dead")
	game.hp = 90
	check(not a.activate(game,func(_state): return false) and a.cooldown == 0, "failed reservation")
	# Route a real keyboard press through Mobile, then reload from disk.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Q
	key.pressed = true
	root.push_input(key,true)
	check(a.cooldown == 12 and game.saves.checkpoint.ability.cooldown == 12, "keyboard reservation")
	game.free()
	game = Scene.instantiate()
	game.save_directory = directory
	root.add_child(game)
	game._continue()
	game.set_physics_process(false)
	check(game.ability.selected == "venom_burst" and game.ability.cooldown == 12 and not game.use_ability(), "disk resume")
	var mobile = game.get_node("Mobile")
	mobile.pause_game()
	game.inventory_ui.open()
	game.ability.update(game,30)
	check(game.ability.cooldown == 12 and not game.use_ability(), "inventory pause")
	game.inventory_ui.close()
	mobile._switch(mobile.Mode.PLAY)
	game.ability.update(game,13)
	var circle: Vector3 = mobile.layout.circle("ability",mobile.area)
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = Vector2(circle.x,circle.y)
	root.push_input(event,true)
	check(game.ability.cooldown == 12,"mobile activation")
	game.free()
	print("Ability checks complete. Failures = ", failures)
	quit(int(failures > 0))
