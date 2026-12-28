extends CanvasLayer

const Layout = preload("res://settings/layout.gd")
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

func reflow() -> void:
	clear_input()
	var viewport := get_viewport()
	safe = viewport.get_visible_rect()
	if OS.has_feature("mobile"):
		var screen := Rect2(DisplayServer.get_display_safe_area())
		var clipped := safe.intersection(viewport.get_screen_transform().affine_inverse() * screen)
		if clipped.has_area():
			safe = clipped
	# Keep the toolbar outside the playable region even when it is hidden.
	var bar := minf(44, safe.size.y / 3)
	area = Rect2(safe.position + Vector2(0, bar), safe.size - Vector2(0, bar))
	$Gear.position = safe.position + Vector2(safe.size.x - 42, 2)
	$Gear.size = Vector2(40, 40)
	$Editor.position = safe.position
	$Editor.size = Vector2(safe.size.x, bar)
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

func _draw_buttons() -> void:
	var surface: Control = $Surface
	for id in layout.entries:
		var circle := layout.circle(id, area)
		var point := Vector2(circle.x, circle.y)
		var active: bool = ($Editor.selected == id if mode == Mode.EDIT else is_held(id))
		var ink := Color("ffe6b4") if active else Color("ecbd76")
		var alpha: float = layout.entries[id].opacity
		surface.draw_circle(point, circle.z, Color(Color("92542f" if active else "201b2d"), alpha))
		ink.a = alpha
		surface.draw_arc(point, circle.z - 1, 0, TAU, 48, ink, 2, true)
		var label: String = labels.get(id, id.to_upper())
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
		var circle := layout.circle(id, area)
		if point.distance_to(Vector2(circle.x, circle.y)) <= circle.z:
			return id
	return ""

func is_held(id: String) -> bool:
	return held.values().has(id)

func clear_input() -> void:
	var previous := held.values()
	held.clear()
	if is_node_ready():
		$Editor.finger = -1
		$Surface.queue_redraw()
	for id in layout.entries:
		if id in previous:
			action_released.emit(id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		clear_input()

func _input(event: InputEvent) -> void:
	if mode == Mode.PLAY and get_tree().paused:
		return
	if event is InputEventKey and event.physical_keycode == KEY_L and mode == Mode.PLAY:
		game._input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if mode in [Mode.PLAY, Mode.EDIT]:
				pause_game()
			else:
				resume()
		elif mode == Mode.PLAY and game:
			if event.physical_keycode == KEY_E:
				_loot()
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
			held[index] = ""
		else:
			_transition(index, "")
			held.erase(index)
			return
	if held.has(index):
		_transition(index, hit(event.position))

func _transition(index: int, id: String) -> void:
	var old: String = held.get(index, "")
	if old == id:
		return
	held[index] = id
	$Surface.queue_redraw()
	if old != "" and not is_held(old):
		action_released.emit(old)
	if id != "":
		action_pressed.emit(id)
		if game and mode == Mode.PLAY and Layout.DEFAULTS.has(id):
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

func pause_game() -> void:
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
		return "%s | %.0f%% block" % [item.label(), item.stat("block")]
	return "%s | %.1f dmg / %.2f speed / %.0f reach" % [item.label(), item.stat("damage"), item.stat("speed"), item.stat("reach")]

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
