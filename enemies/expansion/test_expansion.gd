extends SceneTree

const Registry = preload("registry.gd")
const Brain = preload("brain.gd")
const Trap = preload("res://hazards/trap.gd")
const DT := 1.0 / 60
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func setup(kind: int, elite := false) -> Dictionary:
	game.reset_game()
	game.set_physics_process(false)
	game.enemies.clear()
	game.visuals.clear()
	game.hero = Vector2(430, game.GROUND)
	return Registry.spawn(game, 400, kind, elite)

func exercise(kind: int, late: bool, index: int) -> void:
	var enemy := setup(kind)
	var ai = enemy.brain
	if late:
		enemy.hp = enemy.max_hp / 2
	ai.tick(game, enemy, DT)
	if index > 0:
		ai.state = Brain.State.APPROACH
		ai.cycle = index
		ai.tick(game, enemy, DT)
	var name: String = ai.attack
	var expected: Array = ai.spec.late if late else ai.spec.moves
	check(name == expected[index] and ai.phase == (2 if late else 1), "pattern " + name)
	check(ai.anticipation >= 0.6, "warning " + name)
	var lock: float = ai.zones[0].center
	game.hero.x += 120
	ai.tick(game, enemy, DT)
	check(ai.zones[0].center == lock, "tracking " + name)
	game.hero.x = lock
	while ai.remaining > DT:
		ai.tick(game, enemy, DT)
	check(game.hp == 100, "early hit " + name)
	ai.tick(game, enemy, DT * 1.1)
	check(game.hp == 100 - Brain.MOVES[name][2], "impact " + name)
	game.invulnerable = 0
	for i in 180:
		ai.tick(game, enemy, DT)
		if ai.state == Brain.State.RECOVER:
			break
	check(ai.state == Brain.State.RECOVER and game.hp == 100 - Brain.MOVES[name][2], "repeat " + name)
	for zone in ai.zones:
		zone.age = 0
		zone.spent = false
		game.hero = Vector2(zone.center, game.GROUND - 40)
		game.hp = 100
		zone.tick(game, zone.warning)
		check(game.hp == 100, "jump " + name)
		game.hero.y = game.GROUND
		zone.tick(game, DT)
		check(game.hp == 100 - zone.damage, "zone " + name)
		game.invulnerable = 0

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for kind in 4:
		var old := setup(kind)
		check(old.kind == kind and old.max_hp == [58, 39, 45, 220][kind], "legacy")
	for kind in Registry.TYPES:
		var spec: Dictionary = Registry.TYPES[kind]
		for index in spec.moves.size():
			exercise(kind, false, index)
		for index in spec.get("late", []).size():
			exercise(kind, true, index)
		var enemy := setup(kind)
		game.hero.x = 850
		game._simulate(DT)
		check(enemy.x > 400, "approach")
		game.hero.x = 370
		game._simulate(DT)
		check(enemy.dir == -1 and enemy.brain.state == Brain.State.WINDUP, "turn")
		game.visuals[0].advance(enemy, DT)
		game.queue_redraw()
		await process_frame
		enemy.hp = 0
		for i in 90:
			enemy.brain.tick(game, enemy, DT)
		check(game.hp == 100, "dead enemy")

	var elite := setup(4, true)
	for i in 60:
		elite.brain.tick(game, elite, DT)
	check(elite.brain.follow_up and elite.max_hp == 42, "elite follow-up")
	for i in 64:
		elite.brain.tick(game, elite, DT)
	check(elite.x < 400, "elite retreat")

	for action in ["dodge", "parry", "guard", "jump"]:
		setup(10)
		for i in (35 if action == "jump" else 42):
			game._simulate(DT)
		if action == "guard":
			game.key_guard = true
			game.guarding = true
		else:
			game.perform(action)
		for i in (16 if action == "jump" else 9):
			game._simulate(DT)
		check(game.hp == (88 if action == "guard" else 100), action)

	for id in Trap.DEFINITIONS:
		setup(4)
		var trap := Trap.new(id, 430)
		trap.tick(game, trap.pulse.warning - DT)
		check(game.hp == 100, "trap warning " + id)
		trap.tick(game, DT * 1.1)
		game.invulnerable = 0
		trap.tick(game, trap.pulse.duration)
		check(game.hp == 100 - trap.pulse.damage and trap.remaining > 0, "trap pulse " + id)
		trap.tick(game, trap.rest)
		game.hero.x += 65
		trap.tick(game, trap.pulse.warning)
		check(game.hp == 100 - trap.pulse.damage, "trap escape " + id)
	game.free()
	var preview = load("res://enemies/expansion/preview.tscn").instantiate()
	root.add_child(preview)
	preview.set_physics_process(false)
	var next := InputEventKey.new()
	next.physical_keycode = KEY_N
	next.pressed = true
	for selection in range(4, 17):
		check(preview.selection == selection, "preview selection")
		if selection <= 12:
			var actor: Dictionary = preview.enemies[0]
			actor.hp = 1
			preview.hero.x = actor.x + 25
			preview._simulate(DT)
			preview.visuals[0].advance(actor, DT)
			preview._simulate(actor.brain.anticipation * 0.5)
			preview.queue_redraw()
			await process_frame
			preview._simulate(actor.brain.anticipation * 0.5)
			check(preview.hp < 100, "preview impact %d" % selection)
		else:
			preview.hero.x = 315
			preview._simulate(preview.trap.pulse.warning)
			check(preview.hp < 100, "preview trap")
		preview.queue_redraw()
		await process_frame
		preview._input(next)
	check(preview.selection == 4, "preview wrap")
	print("Expansion failures: ", failures)
	quit(int(failures > 0))
