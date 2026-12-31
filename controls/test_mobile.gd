extends SceneTree

const Layout = preload("res://settings/layout.gd")
const Scene = preload("res://main.tscn")
var failed := false
var path := "user://test-touch-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func touch(index: int, point: Vector2, down := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)

func run() -> void:
	var game = Scene.instantiate()
	var mobile = game.get_node("Mobile")
	mobile.layout = Layout.new(path)
	root.add_child(game)
	await process_frame
	check(not game.is_processing_input() and game.buttons.is_empty(), "legacy routing")
	mobile.register_action("bash", "BASH", Vector2(0.5, 0.4))
	var points := {}
	for id in mobile.layout.entries:
		var c: Vector3 = mobile.layout.circle(id, mobile.area)
		points[id] = Vector2(c.x, c.y)
		if id == "interact":
			check(mobile.hit(points[id]) == (id if mobile.context_label != "" else ""), "context visibility")
		else:
			check(mobile.hit(points[id]) == id, "default hit " + id)
	points.left = points.joystick - Vector2(30,0)
	points.right = points.joystick + Vector2(30,0)
	touch(1, points.left)
	touch(2, points.jump)
	drag(2, points.jump)
	check(game.jumps == 1 and mobile.is_held("left"), "held move with jump")
	drag(1, points.right)
	check(mobile.is_held("right") and not mobile.is_held("left"), "slide")
	touch(3, points.right)
	check(mobile.joystick_finger == 1, "joystick retains owner")
	drag(2, points.bash)
	drag(3, points.bash)
	drag(2, Vector2.ZERO)
	check(mobile.is_held("bash"), "second holder")
	touch(1, points.right, false)
	check(not mobile.is_held("right"), "joystick release")
	drag(3, Vector2.ZERO)
	drag(3, points.bash)
	check(mobile.is_held("bash"), "custom action")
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
	var collected := []
	mobile.collect_requested.connect(func(kind, _item): collected.append(kind))
	mobile.nearby("currency", 1)
	mobile.layout.automatic = true
	for kind in ["weapon", "shield", "material", "currency"]:
		mobile.nearby(kind, 1)
	check(collected == ["material", "currency"], "auto eligibility")
	var item_drop = game.Loot.catalog[1].duplicate(true)
	item_drop.rarity = 1
	game.drops.append({"x": game.hero.x, "weapon": 1, "rarity": 1, "item":item_drop})
	mobile._process(0)
	check(mobile.hit(points.interact) == "interact", "visible loot action")
	touch(6, points.interact)
	check(paused and game.weapon == 0, "compare first")
	mobile.get_node("Comparison/Keep").pressed.emit()
	check(game.drops.size() == 1 and not paused, "decline")
	touch(7, points.interact)
	mobile.get_node("Comparison/Take").pressed.emit()
	check(game.weapon == 1 and game.drops.is_empty(), "equip")
	game.free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Mobile tests ", "FAILED" if failed else "passed")
	quit(int(failed))
