extends SceneTree

# Draws one world object at a time and measures where its pixels land. Needs a
# renderer, so run it under a display:
#   xvfb-run godot --rendering-driver opengl3 --resolution 640x360 -s tests/camera/alignment.gd

const Field = preload("res://hazards/field.gd")
const Trap = preload("res://hazards/trap.gd")
const Warning = preload("res://enemies/expansion_090/warning.gd")
const Encounters = preload("res://bosses/expansion_090/registry.gd")
var game
var pixels := 2.0
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func frame() -> Image:
	game.queue_redraw()
	game.get_node("CombatEffects").queue_redraw()
	game.field.queue_redraw()
	game.get_node("HUD")._physics_process(0)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


# Bounding box, in screen coordinates, of everything `add` put on screen.
func drawn(add: Callable, remove: Callable) -> Rect2:
	var before := await frame()
	add.call()
	var after := await frame()
	remove.call()
	var box := Rect2()
	for y in range(0, after.get_height()):
		for x in range(0, after.get_width()):
			if not before.get_pixel(x, y).is_equal_approx(after.get_pixel(x, y)):
				var pixel := Rect2(Vector2(x, y) / pixels, Vector2.ONE / pixels)
				box = box.merge(pixel) if box.has_area() else pixel
	return box


# `world` is the rectangle the object covers in world coordinates.
func expect(label: String, box: Rect2, world: Rect2, slack := 2.0) -> void:
	checks += 1
	var want := Rect2(game.camera.world_to_screen(world.position), world.size * game.camera.zoom)
	var off := maxf((box.position - want.position).abs()[(box.position - want.position).abs().max_axis_index()],
		(box.end - want.end).abs()[(box.end - want.end).abs().max_axis_index()])
	print("%-22s drawn %s expected %s" % [label, box, want])
	if not box.has_area() or off > slack:
		failures += 1
		push_error("%s is off by %.1f" % [label, off])


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	pixels = root.get_texture().get_image().get_width() / game.get_viewport_rect().size.x
	game.set_physics_process(false)
	for node in [game.get_node("CombatEffects"), game.get_node("HUD")]:
		node.set_physics_process(false)
	for pose in [Vector2(560, 300), Vector2(560, -60)]:
		await objects(pose)
	print("Alignment checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


func objects(hero: Vector2) -> void:
	game.start_run(601)
	game.enemies.clear()
	game.visuals.clear()
	game.platforms.clear()
	game.traps.clear()
	game.art.hide()
	game.get_node("HUD").hide()
	game.get_node("Mobile").hide()
	game.camera.enter(game, Rect2(0, -224, 1120, 704))
	game.hero = hero
	game.camera.cut(game)
	game.player_visual.hide()
	var at := hero + Vector2(60, -40)
	expect("projectile", await drawn(func(): game.arrows.append({"p": at, "v": 200.0}), game.arrows.clear),
		Rect2(at - Vector2(15, 1.5), Vector2(15, 3)))
	expect("particle", await drawn(func(): game.particles.append({"p": at, "v": Vector2.ZERO, "life": 1.0, "color": Color.RED}), game.particles.clear),
		Rect2(at - Vector2.ONE, Vector2(5, 5)))
	var numbers: Array = game.get_node("CombatEffects").numbers
	var label := await drawn(func(): numbers.append({"p":at,"age":0.0,"incoming":false,"text":"123"}), numbers.clear)
	var baseline: Vector2 = game.camera.world_to_screen(at)
	checks += 1
	if not label.has_area() or absf(label.get_center().x - baseline.x) > 2 or absf(label.end.y - baseline.y) > 4:
		failures += 1
		push_error("Damage number %s missed %s" % [label, baseline])
	var flashes: Array = game.get_node("CombatEffects").flashes
	expect("hit flash", await drawn(func(): flashes.append({"p": at, "age": 0.0, "tint": Color.RED, "event": 0, "id": 1}), flashes.clear),
		Rect2(at - Vector2(7, 7), Vector2(14, 14)))
	if hero.y == 300:
		expect("ground drop", await drawn(func(): game.drops.append({"x": hero.x + 80, "rarity": 1, "weapon": 1}), game.drops.clear),
			Rect2(hero.x + 72, 270, 16, 22), 4)
	expect("parry arc", await drawn(func(): game.parry = 0.2, func(): game.parry = 0),
		Rect2(hero + Vector2(2, -62), Vector2(31, 66)), 6)
	game.player_visual.sync_from_game(game)
	var shown: Vector2 = game.player_visual.global_position
	checks += 1
	if shown.distance_to(game.camera.world_to_screen(hero)) > 1:
		failures += 1
		push_error("player visual")
	if hero.y < 300:
		return
	# Danger zones have to match the simulation's own bounds.
	for kind in Trap.DEFINITIONS:
		var trap := Trap.new(kind, 640, 0)
		trap.pulse.age = 0.01
		var span: float = trap.pulse.radius
		var box := await drawn(func(): game.traps.append(trap), game.traps.clear)
		var left: Vector2 = game.camera.world_to_screen(Vector2(640 - span, 300))
		var right: Vector2 = game.camera.world_to_screen(Vector2(640 + span, 300))
		checks += 1
		print("%-22s drawn %.1f..%.1f expected %.1f..%.1f" % ["trap " + kind, box.position.x, box.end.x, left.x, right.x])
		if absf(box.position.x - left.x) > 3 or absf(box.end.x - right.x) > 3:
			failures += 1
			push_error("trap warning " + kind)
	for kind in Field.TYPES:
		var hazard := Field.new({"type": kind, "feet": Vector2(640, 300)})
		game.traversal.surfaces.clear()
		hazard.phase = Field.Phase.WARNING
		var box := await drawn(func(): game.traversal.enabled = true; game.traversal.fields.append(hazard), game.traversal.fields.clear)
		var left: Vector2 = game.camera.world_to_screen(Vector2(640 - hazard.radius, 300))
		var right: Vector2 = game.camera.world_to_screen(Vector2(640 + hazard.radius, 300))
		checks += 1
		print("%-22s drawn %.1f..%.1f expected %.1f..%.1f" % ["hazard " + kind, box.position.x, box.end.x, left.x, right.x])
		if absf(box.position.x - left.x) > 4 or absf(box.end.x - right.x) > 4:
			failures += 1
			push_error("hazard warning " + kind)
	# Boss telegraph: the marked zone is the zone that hurts.
	Encounters.spawn(game, 500, 40)
	var brain = game.enemies[0].brain
	brain.state = brain.State.WINDUP
	brain.attack = "Ice spires"
	brain.anticipation = 1.0
	brain.remaining = 0.5
	game.visuals[0].set("clock", 0.0)
	expect("boss zone", await drawn(func(): brain.zones.append({"x": 700.0, "radius": 40.0, "height": 60.0}), brain.zones.clear),
		Rect2(660, 240, 80, 62))
	var hud = game.get_node("HUD")
	hud.show()
	var plate := await drawn(func(): game.enemies[0].max_hp = game.enemies[0].hp * 2, func(): game.enemies[0].max_hp = game.enemies[0].hp)
	checks += 1
	print("boss nameplate change at ", plate)
	# Numeric HP and the second half of the 286-pixel health track change.
	if absf(plate.end.x - 588) > 2 or absf(plate.end.y - 41) > 1 or absf(plate.position.x - 446) > 2 or plate.position.y < 22:
		failures += 1
		push_error("boss nameplate leaves screen space")
	game.enemies.clear()
	game.visuals.clear()
