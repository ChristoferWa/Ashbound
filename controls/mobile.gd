extends CanvasLayer

const Layout = preload("res://settings/layout.gd")
const HUD = preload("res://ui/hud.gd")
const Game = preload("res://main.gd")
enum Mode { PLAY, MENU, EDIT, COMPARE }

signal action_pressed(id: String)
signal action_released(id: String)
signal collect_requested(kind: String, item: Variant)

var layout := Layout.new()
var mode := Mode.PLAY
var safe := Rect2()
var area := Rect2()
var held := {}
var labels := {}
var game: Game
var original_buttons: Dictionary
var accept_item: Callable
var original_input := false
var joystick_finger := -1
var joystick_axis := 0.0
var joystick_down := false
var context_label := ""

func _ready() -> void:
	game = get_parent() as Game
	if game:
		original_buttons = game.buttons
		game.buttons = {}
		if game.is_node_ready():
			_take_input()
		else:
			game.ready.connect(_take_input, CONNECT_ONE_SHOT)
		held = game.fingers
	$Surface.draw.connect(_draw_buttons)
	$Gear.pressed.connect(pause_game)
	$Gear.draw.connect(_draw_gear)
	$Menu/Edit.pressed.connect(edit)
	$Menu/Resume.pressed.connect(resume)
	$Menu/Auto.toggled.connect(func(enabled): layout.automatic = enabled)
	$Editor.changed.connect($Surface.queue_redraw)
	$Editor.finished.connect(pause_game)
	$Comparison/Keep.pressed.connect(resume)
	$Comparison/Take.pressed.connect(_equip)
	get_viewport().size_changed.connect(reflow)
	reflow()

func _take_input() -> void:
	original_input = game.is_processing_input()
	game.set_process_input(false)

func _exit_tree() -> void:
	clear_input()
	if game:
		game.buttons = original_buttons
		game.set_process_input(original_input)
	if mode != Mode.PLAY:
		get_tree().paused = false

func register_action(id: String, label: String, center: Vector2, diameter := 52.0, opacity := 0.8) -> void:
	layout.register(id, center, diameter, opacity)
	labels[id] = label
	if is_node_ready():
		if mode == Mode.EDIT:
			$Editor.start(layout)
		$Surface.queue_redraw()

static func safe_rect(visible: Rect2, screen: Rect2, screen_transform: Transform2D) -> Rect2:
	var clipped := visible.intersection(screen_transform.affine_inverse() * screen)
	return clipped if clipped.has_area() else visible

static func playable_rect(bounds: Rect2) -> Rect2:
	# Reserve the editor toolbar even in play so controls never shift between modes.
	var bar := minf(44, bounds.size.y / 3)
	return Rect2(bounds.position + Vector2(0, bar), bounds.size - Vector2(0, bar))

func reflow() -> void:
	clear_input()
	var viewport := get_viewport()
	safe = viewport.get_visible_rect()
	if OS.has_feature("mobile"):
		var screen := Rect2(DisplayServer.get_display_safe_area())
		safe = safe_rect(safe, screen, viewport.get_screen_transform())
	area = playable_rect(safe)
	$Gear.position = safe.position + Vector2(safe.size.x - 42, 2)
	$Gear.size = Vector2(40, 40)
	$Editor.position = safe.position
	$Editor.size = Vector2(safe.size.x, area.position.y - safe.position.y)
	for panel in [$Menu, $Comparison]:
		panel.reset_size()
		panel.position = safe.get_center() - panel.size / 2
	$Surface.queue_redraw()

func _draw_gear() -> void:
	var gear: Button = $Gear
	var center := gear.size / 2
	var gold := Color("ecbd76")
	for i in 8:
		var axis := Vector2.RIGHT.rotated(i * TAU / 8)
		gear.draw_line(center + axis * 8, center + axis * 13, gold, 4)
	gear.draw_arc(center, 7, 0, TAU, 32, gold, 5, true)

func _process(_delta: float) -> void:
	if mode == Mode.PLAY:
		if get_tree().paused and not held.is_empty():
			clear_input()
		# Room resets can empty the shared game.fingers dictionary.
		if joystick_finger != -1 and not held.has(joystick_finger):
			_release(joystick_finger)
		context_label = _context()
		$Surface.queue_redraw()

func _context() -> String:
	if not game or game.hp <= 0 or game.won:
		return "RESTART"
	for drop in game.drops:
		if absf(drop.x-game.hero.x) < 100:
			return "LOOT"
	var field = game.get("field")
	if field and field.run:
		if not field.run.nearby(field._room,game.hero).is_empty():
			return "COLLECT"
		for site in field._sites:
			if game.hero.distance_to(site.point) <= 48:
				if site.kind == "chest" and field.run.chest_state(field._room,site.id) != "ready":
					continue
				return {"chest":"OPEN","merchant":"SHOP","rest":"REFILL"}.get(site.kind,"USE")
		if not field.run.bag.is_empty():
			return "BAG"
	return ""

func _visible_action(id: String) -> bool:
	return mode == Mode.EDIT or id != "interact" or context_label != ""

func _icon(surface: Control, id: String, point: Vector2, radius: float, ink: Color) -> void:
	var key := "heart" if id == "heal" else ("loot" if id == "interact" else id)
	if not HUD.GLYPHS.has(key):
		return
	var rows: Array = HUD.GLYPHS[key]
	var px := maxf(1, floorf(radius/5))
	var start := (point-Vector2(rows[0].length(),rows.size())*px/2).round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				surface.draw_rect(Rect2(start+Vector2(x,y)*px,Vector2.ONE*px),ink)

func visual_radius(id: String, radius: float) -> float:
	return radius * 0.875 if id == "joystick" and mode == Mode.PLAY else radius

func _draw_buttons() -> void:
	var surface: Control = $Surface
	for id in layout.entries:
		if not _visible_action(id):
			continue
		var circle := layout.circle(id, area)
		circle.z = visual_radius(id, circle.z)
		var point := Vector2(circle.x, circle.y)
		var active: bool = ($Editor.selected == id if mode == Mode.EDIT else is_held(id))
		var alpha: float = layout.entries[id].opacity
		if id == "joystick" and mode == Mode.PLAY:
			active = joystick_finger != -1
			if not active:
				alpha *= 0.5
		var ink := Color("ffe6b4") if active else Color("ecbd76")
		# Keep the world visible through the pad even at full stick deflection.
		var fill := alpha * 0.45 if id == "joystick" and mode == Mode.PLAY else alpha
		surface.draw_circle(point, circle.z, Color(Color("92542f" if active else "201b2d"), fill))
		ink.a = alpha
		surface.draw_arc(point, circle.z - 1, 0, TAU, 48, ink, 2, true)
		if id == "joystick":
			var offset := Vector2(joystick_axis, 0.65 if joystick_down else 0.0).limit_length()
			var knob := point + offset * circle.z * 0.55
			surface.draw_circle(knob, circle.z * 0.45, Color(ink, fill))
			surface.draw_arc(knob, circle.z * 0.45, 0, TAU, 32, ink, 1.5, true)
			continue
		if mode == Mode.PLAY and id not in ["interact","heal"]:
			_icon(surface,id,point,circle.z,ink)
			continue
		var label: String = labels.get(id, id.to_upper())
		if id == "interact" and mode == Mode.PLAY:
			label = context_label
		if id == "heal" and mode == Mode.PLAY:
			var field = game.get("field")
			label = "HP %d" % field.run.flask.charges if field and field.run else "HEAL"
		var font := ThemeDB.fallback_font
		var pixels := 13
		while pixels > 7 and font.get_string_size(label, 0, -1, pixels).x > circle.z * 1.8:
			pixels -= 1
		surface.draw_string(font, point + Vector2(-circle.z, pixels * 0.35),
			label, HORIZONTAL_ALIGNMENT_CENTER, circle.z * 2, pixels, ink)

func hit(point: Vector2) -> String:
	var keys := layout.entries.keys()
	keys.reverse()
	if mode == Mode.EDIT:
		# The selector also lets users separate completely overlapping buttons.
		keys.erase($Editor.selected)
		keys.push_front($Editor.selected)
	for id in keys:
		if not _visible_action(id):
			continue
		var circle := layout.circle(id, area)
		if point.distance_to(Vector2(circle.x, circle.y)) <= circle.z:
			return id
	return ""

func is_held(id: String) -> bool:
	return held.values().has(id)

func clear_input() -> void:
	var previous := held.values()
	held.clear()
	joystick_finger = -1
	joystick_down = false
	joystick_axis = 0.0
	if is_node_ready():
		$Editor.finger = -1
		$Surface.queue_redraw()
	var released := {}
	for id in previous:
		if id != "" and not released.has(id):
			released[id] = true
			action_released.emit(id)

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			clear_input()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			clear_input()
			reflow()

func _release(index: int) -> void:
	if joystick_finger == index:
		joystick_down = false
		joystick_finger = -1
		joystick_axis = 0.0
	_transition(index, "")
	held.erase(index)

func _input(event: InputEvent) -> void:
	if mode == Mode.PLAY and get_tree().paused:
		if not held.is_empty() or joystick_finger != -1:
			clear_input()
		return
	if event is InputEventKey and event.physical_keycode == KEY_L and mode == Mode.PLAY:
		game._input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			navigate_back()
		elif mode == Mode.PLAY and game:
			if event.physical_keycode == KEY_E:
				_interact()
			else:
				game._input(event)
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if mode == Mode.EDIT:
		$Editor.touch(event, hit(event.position), area)
		return
	if mode != Mode.PLAY:
		return
	var index: int = event.index
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if $Gear.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				pause_game()
				return
			if held.has(index) or joystick_finger == index:
				_release(index)
			if joystick_finger != -1 and not held.has(joystick_finger):
				_release(joystick_finger)
			held[index] = ""
			if hit(event.position) == "joystick" and joystick_finger == -1:
				joystick_finger = index
		else:
			_release(index)
			return
	if held.has(index):
		if joystick_finger == index:
			var circle := layout.circle("joystick",area)
			joystick_down = event.position.y - circle.y > circle.z * 0.55
			joystick_axis = clampf((event.position.x-circle.x)/circle.z,-1,1)
			_transition(index,"left" if joystick_axis < -0.18 else ("right" if joystick_axis > 0.18 else ""))
		else:
			var id := hit(event.position)
			_transition(index,"" if id == "joystick" else id)

func _transition(index: int, id: String) -> void:
	var old: String = held.get(index, "")
	if old == id:
		return
	held[index] = id
	$Surface.queue_redraw()
	if old != "" and not is_held(old):
		action_released.emit(old)
	if id != "":
		if id == "interact":
			_interact()
			return
		action_pressed.emit(id)
		if game and mode == Mode.PLAY and (Layout.DEFAULTS.has(id) or id in ["left","right"]):
			if id == "loot":
				_loot()
			else:
				game.perform(id)

func _switch(next: Mode) -> void:
	clear_input()
	mode = next
	get_tree().paused = mode != Mode.PLAY
	$Shade.visible = mode in [Mode.MENU, Mode.COMPARE]
	$Gear.visible = mode == Mode.PLAY
	$Menu.visible = mode == Mode.MENU
	$Comparison.visible = mode == Mode.COMPARE
	$Editor.visible = mode == Mode.EDIT
	$Surface.visible = mode in [Mode.PLAY, Mode.EDIT]
	reflow()

func navigate_back() -> void:
	if mode in [Mode.PLAY, Mode.EDIT]:
		pause_game()
	else:
		resume()

func pause_game() -> void:
	if game and game.has_method("cancel_combat_input"):
		clear_input()
		game.cancel_combat_input()
	if mode == Mode.EDIT:
		_save()
	$Menu/Auto.set_pressed_no_signal(layout.automatic)
	_switch(Mode.MENU)

func _save() -> void:
	if layout.save() != OK:
		push_error("Cannot save touch controls")
		$Menu/Title.text = "Could not save settings"
	else:
		$Menu/Title.text = "PAUSED"

func edit() -> void:
	$Editor.start(layout)
	_switch(Mode.EDIT)

func resume() -> void:
	if mode == Mode.MENU:
		_save()
	accept_item = Callable()
	_switch(Mode.PLAY)

func nearby(kind: String, item: Variant) -> void:
	if mode == Mode.PLAY and layout.automatic and kind in ["currency", "material"]:
		collect_requested.emit(kind, item)

func compare(kind: String, current: String, offered: String, equip: Callable) -> void:
	if mode != Mode.PLAY or kind not in ["weapon", "shield"]:
		return
	accept_item = equip
	$Comparison/Stats.text = "%s\nCurrent   %s\nFound   %s" % [kind.capitalize(), current, offered]
	_switch(Mode.COMPARE)

func _equip() -> void:
	var callback := accept_item
	resume()
	if callback.is_valid():
		callback.call()

func _summary(item) -> String:
	if item == null:
		return "None"
	if item.slot == 1:
		return "%s | %.0f%% block" % [item.label(), item.stat("block")] + item.comparison_suffix()
	return "%s | %.1f dmg / %.2f speed / %.0f reach" % [item.label(), item.stat("damage"), item.stat("speed"), item.stat("reach")] + item.comparison_suffix()

func _interact() -> void:
	if game.hp <= 0 or game.won:
		game.perform("loot")
		return
	for drop in game.drops:
		if absf(drop.x-game.hero.x) < 100:
			_loot()
			return
	action_pressed.emit("interact")

func _loot() -> void:
	if game.hp <= 0 or game.won:
		game.perform("loot")
		return
	if game.get("pending_hit"):
		return
	for i in range(game.drops.size()-1,-1,-1):
		var drop := game.drops[i]
		if absf(drop.x-game.hero.x) < 100:
			var item = drop.get("item")
			if item == null:
				game.perform("loot")
				return
			var gear = game.get("gear")
			compare("shield" if item.slot == 1 else "weapon", _summary(gear.current(item.slot)), _summary(item), Callable(game,"equip_drop").bind(drop))
			return
