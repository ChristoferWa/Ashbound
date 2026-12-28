extends SceneTree

var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func setup(kind: int, distance: float) -> Dictionary:
	game.reset_game()
	game.enemies.clear()
	game.spawn(400, kind)
	game.hero.x = 400 + distance
	return game.enemies[0]

func frames(count: int) -> void:
	for i in count:
		game._simulate(1.0 / 60)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(game.platforms.size() == 3 and game.enemies.size() == 3, "room layout")
	var e := setup(0, 60)
	frames(20)
	check(e.x > 400 and game.hp == 100, "guard approaches")
	frames(35)
	check(game.hp == 100, "guard anticipation")
	frames(12)
	check(game.hp == 88, "one thrust")
	var stop: float = e.x
	game.hero.x += 120
	frames(35)
	check(e.x == stop, "guard recovery")

	e = setup(1, 80)
	frames(32)
	check(e.x < 400 and game.arrows.is_empty(), "archer retreats")
	game.hero.x = 300
	frames(66)
	check(game.arrows.size() == 1 and game.arrows[0].v > 0, "locked single arrow")
	frames(40)
	check(game.hp == 100, "crossing behind avoids shot")

	e = setup(2, 80)
	frames(32)
	check(e.x == 400 and game.hp == 100, "stalker crouches")
	frames(22)
	check(is_equal_approx(e.x, 488) and game.hp == 87, "bounded pounce")
	e = setup(2, 70)
	frames(30)
	game.perform("dodge")
	frames(30)
	check(game.hp == 100, "dodge avoids pounce")

	e = setup(3, 180)
	frames(57)
	check(e.brain.attack == "Charge" and e.x == 400, "charge warning")
	game.hero.x = 350
	frames(40)
	check(e.x == 620 and game.hp == 100, "charge misses without tracking")
	frames(60)
	check(e.x == 620 and e.brain.state == e.brain.State.RECOVER, "charge punish window")
	e = setup(3, 40)
	frames(61)
	check(e.brain.attack == "Overhead smash" and game.hp == 100, "smash warning")
	game.perform("parry")
	frames(12)
	check(game.hp == 100 and game.parry == 0, "parry smash")
	e = setup(3, 70)
	e.hp = 110
	frames(35)
	check(e.brain.phase == 2 and e.brain.attack == "Sweep", "phase two sweep")
	game.perform("jump")
	frames(22)
	check(game.hp == 100 and e.brain.state == e.brain.State.RECOVER, "jump over sweep")
	e.hp = 0
	frames(180)
	check(game.hp == 100, "dead boss stays inactive")
	print("Combat failures: ", failures)
	quit(int(failures > 0))
