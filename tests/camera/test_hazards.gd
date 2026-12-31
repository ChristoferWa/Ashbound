extends SceneTree

const Field = preload("res://hazards/field.gd")
const Room = preload("res://traversal/room.gd")
const DT := 1.0 / 60

func _initialize():
	run.call_deferred()

func run():
	var game = preload("res://traversal/demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var room = game.traversal
	room.fields.clear()
	room.grace = 0
	var reference := []
	for biome in Room.PATTERNS:
		for kind in Room.PATTERNS[biome]:
			var desc = {"type":kind, "feet":Vector2(650 - Field.TYPES[kind][4], 300)}
			room.fields.append(Field.new(desc))
			reference.append(Field.new(desc))
	var safe := Rect2(4, 6, 630, 350)
	game.get_node("Mobile").safe = safe
	var x := 0.0
	var y := 0.0
	var active := {}
	for frame in 720:
		# Enter from the left, reverse, climb, then plunge. Stay clear of damage.
		game.hero = [Vector2(100,300),Vector2(480,300),Vector2(380,-60),Vector2(100,300)][frame / 180]
		game.velocity.x = 200 if frame < 360 else -200
		game.camera.track(game, DT)
		room.finish(game, DT)
		# Independent 0.9.0 main.gd and traversal/room.gd visibility oracle.
		x = lerpf(x, clampf(game.hero.x - 270, 0, 480), DT * 7)
		y = lerpf(y, clampf(game.hero.y - safe.position.y - 156, room.ceiling, 0), 1 - exp(-7 * DT))
		y = clampf(y, game.hero.y - safe.end.y + 24, game.hero.y - safe.position.y - 72)
		y = clampf(y, room.ceiling, 0)
		for i in reference.size():
			var f = reference[i]
			var p = f.feet - Vector2(x,y)
			f.tick(game, DT, p.x - f.radius > safe.position.x and p.x + f.radius < safe.end.x and p.y >= safe.position.y + 48 and p.y < safe.end.y)
			var actual = room.fields[i]
			assert(actual.phase == f.phase and actual.elapsed == f.elapsed, "%s frame %d" % [f.kind,frame])
			if actual.phase == Field.Phase.ACTIVE:
				active[f.kind] = true
	assert(active.size() == 10)
	game.free()
	print("Matched 7200 hazard phase and timer samples")
	quit()
