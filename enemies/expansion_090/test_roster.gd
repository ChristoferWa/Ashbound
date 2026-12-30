extends SceneTree

const Scene = preload("res://main.tscn")
const Registry = preload("registry.gd")
const Kinds = preload("kinds.gd")
const Legacy = preload("res://enemies/expansion/registry.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Controller = preload("res://abilities/controller.gd")
const Adapter = preload("res://relics/adapter.gd")
const Hits = preload("res://combat/hits.gd")
const DT := 1.0 / 60
var game
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func setup(kind: int, modifier := "") -> Dictionary:
	game.enemies.clear()
	game.visuals.clear()
	game.drops.clear()
	game.dead.clear()
	game.hp = 100
	game.invulnerable = 0
	game.freeze = 0
	game._clear_actions()
	game.hero = Vector2(430,300)
	game.facing = -1
	return Registry.spawn(game, kind, Vector2(400,300), "floor", 0, modifier)


func lifecycle(kind: int) -> void:
	var enemy := setup(kind)
	var ai = enemy.brain
	var view = game.visuals[0]
	check(enemy.kind == kind and view.kind == kind, "parallel arrays %d" % kind)
	game.hero.x = 900
	ai.tick(game, enemy, DT)
	check(ai.idle and enemy.x == 400, "detection %d" % kind)
	game.hero.x = 750
	ai.tick(game, enemy, DT)
	check(not ai.idle and enemy.x > 400, "approach %d" % kind)
	game.hero.x = 430
	ai.tick(game, enemy, DT)
	check(ai.state == ai.State.WINDUP and ai.anticipation >= .6 and ai.zones.size() > 0, "tell %d" % kind)
	var target: float = ai.zones[0].center
	for i in 480:
		ai.tick(game, enemy, DT)
		if ai.state != ai.State.WINDUP:
			break
		check(game.hp == 100 and ai.zones[0].center == target, "early hit or moved mark %d" % kind)
	check(ai.state == ai.State.ACTIVE and ai.elapsed >= ai.anticipation, "active %d" % kind)
	for i in 420:
		ai.tick(game, enemy, DT)
		if ai.state == ai.State.RECOVER:
			break
	check(game.hp < 100 and ai.remaining >= .75, "impact and recovery %d" % kind)
	var rest: float = ai.remaining
	ai.tick(game, enemy, rest - DT)
	check(ai.state == ai.State.RECOVER, "recovery floor %d" % kind)
	ai.tick(game, enemy, DT * 2)
	check(ai.state == ai.State.APPROACH, "cycle %d" % kind)
	enemy.hp -= 1
	enemy.hurt = .16
	ai.tick(game, enemy, DT)
	check(ai.stagger > 0, "stagger %d" % kind)
	enemy.hp = 0
	ai.tick(game, enemy, DT)
	view.advance(enemy, DT)
	check(ai.dead and ai.zones.is_empty() and view.pose == "death", "death %d" % kind)


func targeting() -> void:
	for kind in [13, 14, 17, 19, 22, 23, 25, 26, 27, 28]:
		var enemy := setup(kind)
		var ai = enemy.brain
		ai.tick(game, enemy, DT)
		game.hero = Vector2(310, 170)
		for i in 250:
			ai.tick(game, enemy, DT)
			if ai.state == ai.State.RECOVER:
				break
		check(game.hp == 100, "sidestep %d" % kind)
	for kind in [14,26]:
		var enemy := setup(kind)
		game.hero = Vector2(580,190)
		var ai = enemy.brain
		ai.tick(game,enemy,DT)
		var shot = ai.zones[0]
		check(shot.projectile and shot.finish.y < shot.start.y, "aim up")
		ai.tick(game,enemy,ai.anticipation + .05)
		check(game.hp == 100 and shot.position.x > shot.start.x, "projectile travel")
		ai.tick(game,enemy,1.3)
		check(game.hp < 100 and shot.spent, "swept projectile hit")
		var after: int = game.hp
		game.invulnerable = 0
		ai.tick(game,enemy,.1)
		check(game.hp == after, "single projectile contact")


func vertical() -> void:
	setup(13)
	game.platforms.assign([Rect2(300,190,170,10)])
	game.hero = Vector2(355,190)
	var enemy = game.enemies[0]
	var hp: int = enemy.hp
	game.facing = 1
	Hits.resolve(game,90,25,false)
	check(enemy.hp == hp, "weapon cannot hit below ledge")
	for i in 60:
		enemy.brain.tick(game,enemy,DT)
	check(enemy.y == 190 and enemy.brain.lift == 110, "climb")
	game.hero.y = 300
	for i in 240:
		enemy.brain.tick(game,enemy,DT)
	check(enemy.y == 300, "descend")
	check(Registry.spawn(game,16,Vector2(350,190),"ledge").is_empty(), "heavy surface")
	check(Registry.spawn(game,14,Vector2(90,190),"ledge").is_empty(), "missing ledge")
	var archer := Registry.spawn(game,14,Vector2(330,190),"ledge")
	check(archer.y == 190 and archer.brain.lift == 110, "ledge spawn")
	var flyer := Registry.spawn(game,26,Vector2(400,142),"air")
	check(flyer.y == 142 and flyer.brain.lift == 158, "air spawn")


func elites() -> void:
	var badges := {}
	for modifier in Registry.MODIFIERS:
		var enemy := setup(13, modifier)
		var ai = enemy.brain
		var view = game.visuals[0]
		check(enemy.elite and enemy.modifier == modifier and enemy.hp == 80, "elite " + modifier)
		badges[str(view.BADGES[modifier])] = true
		ai.tick(game, enemy, DT)
		match modifier:
			"armored":
				game.hero.x = 350
				check(ai.mitigate(game, enemy, 100, false) == 85, "armor")
			"swift":
				ai.state = ai.State.APPROACH
				game.hero.x = 710
				ai.tick(game,enemy,.2)
				check(enemy.x > 410, "swift")
			"empowered": check(ai.zones[0].damage == 20, "empowered")
			"regenerating":
				enemy.hp = 40
				for i in 1200:
					ai.tick(game,enemy,DT)
				check(enemy.hp == 52 and ai.regen_left == 0, "bounded regen")
			"volatile": check(ai.zones.size() == 2 and ai.zones[1].warning > ai.anticipation, "volatile")
			"relentless":
				for i in 150:
					ai.tick(game,enemy,DT)
				check(ai.chained and ai.state == ai.State.RECOVER, "bounded follow-up")
	check(badges.size() == 6 and setup(13, "swift+volatile").is_empty(), "one modifier only")
	var enemy := setup(13)
	for i in 110:
		enemy.hurt = .16
		enemy.hp -= 0.1
		enemy.brain.tick(game,enemy,DT)
	check(game.hp < 100, "repeated hits cannot permanently interrupt")


func generation() -> void:
	var stats := Ledger.fresh()
	for biome in range(5,9):
		var ids := Registry.query(biome)
		check(ids.size() == 4 and ids == Registry.query(Kinds.BIOMES[biome-5]), "biome query")
		for kind in ids:
			var info := Registry.spec(kind)
			check(kind in Registry.query(biome,info.role,"floor"), "role")
			check(Registry.spec(kind,24).speed > info.speed and Registry.spec(kind,24).hp == info.hp, "depth")
			Ledger.encounter(stats, kind, true)
			check(stats.bestiary[Kinds.SPECIES[kind]] == 1, "bestiary")
		var points := []
		for i in 6:
			points.append({"position": Vector2(250 + i*90,300)})
		var batch := Registry.encounter(biome,points,91,12,true)
		check(batch == Registry.encounter(biome,points,91,12,true), "determinism")
		check(batch.size() == 3 and batch.filter(func(u): return u.rank == "elite").size() == 1, "budget")
		check(batch.filter(func(u): return Registry.spec(u.kind).role in ["caster","ranged"]).size() <= 1, "backline limit")
	check(stats.enemies_defeated == 16 and stats.bosses_defeated == 0, "ordinary classification")
	for kind in range(40,48):
		var spawned: Dictionary = Legacy.spawn(game, 310, kind)
		check(Kinds.is_boss(kind) and not Kinds.ordinary(kind) and not spawned.is_empty() and spawned.get("kind") == kind and Registry.spec(kind).is_empty(), "boss dispatch and ordinary roster reservation")
	check(Registry.query("unknown").is_empty(), "unknown biome")


func interactions() -> void:
	var enemy := setup(21)
	var ability := Controller.new()
	ability.selected = "shield_bash"
	enemy.brain.tick(game,enemy,DT)
	ability._hit(game, enemy, 10)
	check(enemy.hp == 62 and enemy.brain.state == enemy.brain.State.RECOVER and enemy.brain.zones.is_empty(), "bash interrupts")
	ability.selected = "frost_nova"
	ability._hit(game,enemy,1)
	check(ability.speed_factor(enemy) == .5, "ability slow")
	ability.selected = "flame_wave"
	ability._hit(game,enemy,1)
	var before: int = enemy.hp
	game.effects.tick_status_effects(game,.5)
	check(enemy.hp == before-2 and enemy.statuses.has("fire"), "burn")
	var ctx := Adapter.impact(Adapter.index_room("test",game.enemies),"test/0",100)
	check(ctx.burning and not ctx.boss, "relic context")
	game.gear.current(0).affixes.assign(["poison","chilling"])
	game.effects.on_hit(game,enemy)
	check(enemy.statuses.has("poison") and enemy.has("chill"), "affix clocks")
	enemy.hp = 1
	game.effects.tick_status_effects(game,1)
	game._simulate(DT)
	var serial: int = game.field.run._serial
	game.effects.on_kill(game,enemy)
	game._simulate(DT)
	check(game.drops.size() == 1 and game.field.run._serial == serial and serial > 0, "single loot and economy credit")


func run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for kind in Registry.ROSTER:
		lifecycle(kind)
		await process_frame
	targeting()
	vertical()
	elites()
	generation()
	interactions()
	print("Roster checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))
