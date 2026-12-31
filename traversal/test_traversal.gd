extends SceneTree

const Lab = preload("res://traversal/demo.tscn")
const Field = preload("res://hazards/field.gd")
const Room = preload("res://traversal/room.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func touch(mobile, id: String, finger: int, down := false) -> void:
	var circle: Vector3 = mobile.layout.circle(id, mobile.area)
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = Vector2(circle.x, circle.y + (circle.z * .8 if down else 0.0))
	event.pressed = true
	mobile._input(event)

func run() -> void:
	var game = Lab.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var room = game.traversal
	var mobile = game.get_node("Mobile")
	check(room.fields.size() == 2 and room.slippery(Vector2(155,240)), "ice")
	check(game.enemies[0].floor_y == 120, "elevated spawn")
	game.hero = Vector2(206,232)
	game.velocity = Vector2(0,200)
	game._simulate(.05)
	check(game.hero.y == 240 and game.velocity.y == 0, "landing")
	touch(mobile, "joystick", 1, true)
	touch(mobile, "jump", 2)
	check(game.hero.y > 240 and game.velocity.y > 0, "touch drop")
	mobile.clear_input()
	game.hero = Vector2(200,240)
	game.velocity = Vector2.ZERO
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	mobile._input(key)
	check(game.velocity.y < 0 and not mobile.joystick_down, "keyboard jump")
	game.velocity = Vector2.ZERO
	game.jumps = 0
	var down := InputEventKey.new()
	down.physical_keycode = KEY_S
	down.keycode = KEY_S
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	mobile._input(key)
	check(game.velocity.y > 0, "keyboard drop")
	down = down.duplicate()
	down.pressed = false
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	var ledge = room.surfaces[1]
	ledge.tick(.01,true)
	ledge.tick(.85,false)
	check(not ledge.available, "crumble")
	ledge.tick(2.4,false)
	check(ledge.available, "recover")
	game.hero = Vector2(500,-60)
	game.camera.track(game,1)
	check(game.camera.position.y < -150 and game.camera.position.y >= room.ceiling, "vertical camera")
	game.next_station()
	check(game.camera.position.y == roundf(game.camera._rest()) and room.fields.size() == 3, "transition cleanup")
	check(is_equal_approx(game.position.y, -game.camera.position.y * game.camera.zoom), "transition applies vertical scroll once")
	game.hero = Vector2(280,180)
	room.advance(game,2)
	check(game.hero == Vector2(325,180), "carry")
	game.hero = Vector2(630,280)
	game.velocity = Vector2.ZERO
	game.dodge_time = .2
	game.facing = 1
	game._simulate(.08)
	check(game.hero.x == 637, "dodge vs solid")
	var ability := preload("res://abilities/controller.gd").new()
	ability.select("shade","shadowstep")
	ability.begin()
	game.hero = Vector2(630,280)
	check(ability._destination(game) == 637, "shadowstep vs solid")
	check(room.shadowstep(Vector2(210,300),365) < 323, "shadowstep vs lava")
	check(room.blocked(Vector2(600,250),Vector2(760,250)), "projectile vs solid")
	check(room.ceiling_hit(Vector2(670,300),Vector2(670,276)) == 294, "solid underside")
	game.next_station()
	check(room.surfaces[1].kind == "stone", "cathedral")
	game.next_station()
	room.advance(game,3)
	check(not room.surfaces[0].available, "vanish")
	room.advance(game,1.1)
	check(room.surfaces[0].available, "return")
	var gravity = room.fields[1]
	gravity.phase = Field.Phase.ACTIVE
	check(room.gravity(gravity.feet) < 1 and room.gravity(Vector2(70,300)) == 1, "local gravity")
	game.set_physics_process(true)
	paused = true
	var time: float = room.surfaces[0].elapsed
	await physics_frame
	await physics_frame
	check(room.surfaces[0].elapsed == time, "pause")
	paused = false
	game.set_physics_process(false)
	game.hero = Vector2(390,300)
	for kind in Field.TYPES:
		var hazard := Field.new({"type":kind,"feet":game.hero})
		game.hp = 100
		game.invulnerable = 0
		game.parry = 0
		game.dodge_time = 0
		hazard.tick(game,hazard.cooldown,true)
		hazard.tick(game,hazard.warning - .01,true)
		check(hazard.phase == Field.Phase.WARNING and game.hp == 100, kind + " warning")
		hazard.tick(game,.02,true)
		hazard.tick(game,hazard.duration * .5,true)
		check(game.hp == 100 - hazard.damage, kind + " active")
		game.invulnerable = 0
		hazard.tick(game,.01,true)
		hazard.tick(game,hazard.duration,true)
		hazard.tick(game,hazard.cooldown - .01,true)
		check(game.hp == 100 - hazard.damage and hazard.phase == Field.Phase.REST, kind + " cooldown")
		hazard.tick(game,.02,true)
		hazard.tick(game,1,false)
		check(hazard.phase == Field.Phase.REST, kind + " hidden")
	var immune := Field.new({"type":"spikes","feet":game.hero})
	game.invulnerable = 1
	game.hp = 100
	immune.tick(game,3,true)
	immune.tick(game,1,true)
	game.invulnerable = 0
	immune.tick(game,.1,true)
	check(immune.spent and game.hp == 100, "i-frames consume pulse")
	var data: Dictionary = game.campaign.room()
	data.traversal.hazards.append({"type":"lava","feet":data.spawn_points.player})
	room.configure(game,data)
	check(room.fields.size() == 2 and room.grace > 0, "safe restart")
	data.erase("traversal")
	data.hazards = [{"type":"marker","bounds":Rect2(400,280,40,20)}]
	data.enemies = []
	data.room_seed = 41
	for id in Room.BIOMES:
		data.biome_id = id
		var plan := Room.descriptors(data)
		check(plan == Room.descriptors(data) and plan.hazards[0].type in Room.PATTERNS[id], "seed %d" % id)
	data.biome_id = 1
	room.configure(game,data)
	check(not room.enabled and room.fields.is_empty() and room.surfaces.is_empty(), "legacy cleanup")
	check(room.landing(230,Vector2(175,256),game.platforms) == 240, "legacy landing")
	game.free()
	print("Traversal failures = ",failures)
	quit(int(failures > 0))
