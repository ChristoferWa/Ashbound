extends SceneTree

const Layout = preload("res://settings/layout.gd")
const Scene = preload("res://persistence/campaign.tscn")
var failed := false
var path := "user://test-touch-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func touch(index: int, point: Vector2, down := true, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)

func drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)

func run() -> void:
	var game = Scene.instantiate()
	game.save_directory = "user://touch-run-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var mobile = game.get_node("Mobile")
	mobile.layout = Layout.new(path)
	root.add_child(game)
	await process_frame
	game._new_run()
	game.set_physics_process(false)
	mobile._process(0)
	check(not game.is_processing_input() and game.buttons.is_empty(), "legacy routing")
	mobile.register_action("bash", "BASH", Vector2(0.5, 0.4))
	var points := {}
	for id in mobile.layout.entries:
		var c: Vector3 = mobile.layout.circle(id, mobile.area)
		points[id] = Vector2(c.x, c.y)
		var expected = "" if id == "interact" and mobile.context_label == "" else id
		check(mobile.hit(points[id]) == expected, "default hit " + id)
	check_layout(mobile)
	var left: Vector2 = points.joystick - Vector2(46, 0)
	var right: Vector2 = points.joystick + Vector2(46, 0)
	touch(1, left)
	touch(2, points.jump)
	drag(2, points.jump)
	check(game.jumps == 1 and mobile.is_held("left"), "held move with jump")
	drag(1, right)
	check(mobile.is_held("right") and not mobile.is_held("left"), "slide")
	check(mobile.joystick_finger == 1, "joystick retains owner")
	touch(3, points.attack)
	check(game.attack_time > 0 and mobile.is_held("right"), "moving attack")
	touch(8, points.attack)
	touch(8, Vector2.ZERO, false)
	check(mobile.is_held("attack"), "second holder")
	drag(3, Vector2.ZERO)
	check(not mobile.is_held("attack"), "leave attack")
	drag(3, points.bash)
	check(mobile.is_held("bash"), "custom action")
	drag(2, points.bash)
	drag(2, Vector2.ZERO)
	check(mobile.is_held("bash"), "second bash holder")
	drag(1, points.dodge)
	check(mobile.joystick_axis == 1 and not mobile.is_held("dodge"), "stick capture")
	touch(1, Vector2.ZERO, false, true)
	check(mobile.joystick_finger == -1 and mobile.is_held("bash"), "cancel one")
	for notice in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		touch(1, points.joystick + Vector2(20, 32))
		touch(2, points.jump)
		check(mobile.joystick_down, "down before interruption")
		mobile.notification(notice)
		drag(1, right)
		check(game.fingers.is_empty() and not mobile.joystick_down and mobile.joystick_axis == 0, "interrupt")
	game.attack_time = 0
	game.jumps = 1
	game.velocity = Vector2.ZERO
	touch(1, points.parry)
	check(game.guarding and game.parry > 0, "parry")
	game.cooldown = 0
	touch(1, points.dodge)
	check(game.dodge_time > 0 and not mobile.is_held("parry"), "reuse index")
	game.dodge_time = 0
	touch(4, mobile.get_node("Gear").get_global_rect().get_center())
	check(paused and mobile.get_node("Menu").visible, "gear")
	mobile.edit()
	check(paused and game.fingers.is_empty(), "pause releases")
	var target := Vector2(180, 160)
	touch(5, points.attack)
	drag(5, target)
	touch(5, target, false)
	mobile.get_node("Editor/Diameter").value = 80
	mobile.get_node("Editor/Alpha").value = 40
	check(game.attack_time == 0 and game.fingers.is_empty(), "edit isolated")
	check(mobile.hit(target + Vector2(39, 0)) == "attack" and
		mobile.hit(target + Vector2(41, 0)) == "" and mobile.hit(points.attack) == "", "radius")
	mobile.pause_game()
	mobile.get_node("Menu/Auto").button_pressed = false
	mobile.resume()
	drag(2, points.jump)
	check(game.jumps == 1, "ignore stale drag")
	var loaded := Layout.new(path)
	var item: Dictionary = loaded.entries.attack
	check(item.center.is_equal_approx((target - mobile.area.position) / mobile.area.size)
		and item.size == 80 and is_equal_approx(item.opacity, 0.4) and not loaded.automatic, "reload")
	item.center = Vector2(1, 0)
	check(loaded.circle("attack", Rect2(20, 10, 800, 300)) == Vector3(780, 50, 40), "safe edges")
	loaded.reset()
	check(loaded.save() == OK and Layout.new(path).entries == Layout.new(path).defaults, "reset")
	var legacy := ConfigFile.new()
	var custom := {"center": Vector2(0.25, 0.75), "size": 72.0, "opacity": 0.6}
	legacy.set_value("buttons", "joystick", custom)
	check(legacy.save(path) == OK, "legacy settings fixture")
	var restored := Layout.new(path)
	check(restored.entries.joystick == custom and restored.entries.jump == restored.defaults.jump, "partial settings")
	var collected := []
	mobile.collect_requested.connect(func(kind, _item): collected.append(kind))
	mobile.nearby("currency", 1)
	mobile.layout.automatic = true
	for kind in ["weapon", "shield", "material", "currency"]:
		mobile.nearby(kind, 1)
	check(collected == ["material", "currency"], "auto eligibility")
	var item_drop = game.Loot.catalog[2].duplicate(true)
	var original = game.gear.current(0)
	game.drops.append({"x": game.hero.x, "weapon": 2, "rarity": 1, "item": item_drop})
	mobile._process(0)
	check(mobile.hit(points.interact) == "interact", "visible loot action")
	touch(6, points.interact)
	check(paused and game.gear.current(0) == original, "compare first")
	mobile.get_node("Comparison/Keep").pressed.emit()
	check(game.drops.size() == 1 and not paused, "decline")
	touch(7, points.interact)
	mobile.get_node("Comparison/Take").pressed.emit()
	check(game.gear.current(0) == item_drop and game.weapon == 2 and game.drops.is_empty(), "equip")
	game.hp = 50
	touch(9, points.heal)
	check(game.field.run.flask.remaining > 0, "flask")
	game.field.run.flask.cancel()
	touch(10, points.ability)
	check(game.ability.cooldown > 0, "ability")
	game.free()
	var lab = preload("res://traversal/demo.tscn").instantiate()
	lab.get_node("Mobile").layout = Layout.new(path + ".lab")
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.hero = Vector2(206, 240)
	lab.velocity = Vector2.ZERO
	touch(1, points.joystick + Vector2(0, 32))
	touch(2, points.jump)
	check(lab.hero.y > 240 and lab.velocity.y > 0, "down + jump through ledge")
	touch(1, Vector2.ZERO, false)
	check(not lab.get_node("Mobile").joystick_down, "release down off pad")
	lab.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Mobile tests ", "FAILED" if failed else "passed")
	quit(int(failed))

func check_layout(mobile) -> void:
	var joy: Vector3 = mobile.layout.circle("joystick", mobile.area)
	check(joy.x == 48 and joy.y > 300 and joy.z == 48, "lower left target")
	check(mobile.visual_radius("joystick", joy.z) == 42, "compact stick")
	var old := root.canvas_transform
	root.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))
	mobile.reflow()
	check(mobile.layout.circle("joystick", mobile.area) == joy and
		mobile.get_node("Surface").get_global_transform_with_canvas() == Transform2D.IDENTITY, "camera zoom")
	root.canvas_transform = old
	for width in [1920, 2340, 2400]:
		var scale_factor := 1080.0 / 360
		var offset := Vector2((width - 1920) / 2.0, 0)
		var screen := Rect2(96, 24, width - 144, 1008)
		var transform := Transform2D.IDENTITY.scaled(Vector2.ONE * scale_factor)
		transform.origin = offset
		var safe: Rect2 = mobile.safe_rect(Rect2(0, 0, 640, 360), screen, transform)
		check(safe.position.y == 8 and safe.end.y == 344 and safe.position.x == (32 if width == 1920 else 0), "safe transform")
		var area: Rect2 = mobile.playable_rect(safe)
		var circles := []
		for id in mobile.layout.entries:
			var c: Vector3 = mobile.layout.circle(id, area)
			var center := Vector2(c.x, c.y)
			check(area.encloses(Rect2(center - Vector2.ONE*c.z, Vector2.ONE*c.z*2)), "safe " + id)
			for other in circles:
				check(center.distance_to(Vector2(other.x, other.y)) > c.z + other.z, "spacing " + id)
			circles.append(c)
