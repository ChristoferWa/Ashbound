extends Node2D

const Character = preload("res://visuals/characters/controller.gd")
const NAMES := ["Vanguard", "Shade", "Ashweaver", "Revenant"]
const LOADOUTS := [[0, 2, 8, 11], [1, 6, 3, 5], [4, 9, 10, 7]]
const SHIELDS := [[1, -1, -1, 2], [4, 2, 0, 3], [0, -1, 3, 4]]
const TIERS := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
var actors: Array[Node2D] = []
var action := 0
var set_index := 0
var tier := 2
var elapsed := 0.0
var automatic := true
var facing := 1
var cycle: Button

func _ready() -> void:
	for id in Character.SHEETS:
		var actor := Character.new()
		actor.character_id = id
		add_child(actor)
		actors.append(actor)
	cycle = _button("Auto · on", 12, 104, _toggle)
	_button("‹", 124, 54, _step.bind(-1))
	_button("›", 184, 54, _step.bind(1))
	_button("Loadout", 246, 122, _loadout)
	_button("Rarity", 376, 122, _rarity)
	_button("Turn", 506, 122, _turn)
	_show_pose()

func _button(title: String, x: int, width: int, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.position = Vector2(x, 297)
	button.size = Vector2(width, 48)
	button.pressed.connect(callback)
	add_child(button)
	return button

func _toggle() -> void:
	automatic = not automatic
	cycle.text = "Auto · on" if automatic else "Auto · off"

func _step(amount: int) -> void:
	if automatic:
		_toggle()
	action = posmod(action + amount, Character.FPS.size())
	elapsed = 0
	queue_redraw()

func _loadout() -> void:
	set_index = (set_index + 1) % LOADOUTS.size()

func _rarity() -> void:
	tier = (tier + 1) % 5
	queue_redraw()

func _turn() -> void:
	facing *= -1

func _process(delta: float) -> void:
	elapsed += delta
	if automatic and elapsed >= 2.4:
		action = (action + 1) % Character.FPS.size()
		elapsed = 0
		queue_redraw()
	_show_pose()

func _show_pose() -> void:
	var state: StringName = Character.FPS.keys()[action]
	var phase := fmod(elapsed, 1.2) / 1.2
	for i in actors.size():
		var height := 18 if state in [&"jump", &"fall"] else 0
		var progress := -1.0 if state in Character.LOOPS else minf(phase * 1.3, 1)
		actors[i].present(Vector2(86 + i * 156, 205 - height), facing, state, progress,
			LOADOUTS[set_index][i], SHIELDS[set_index][i], (tier + i) % 5)

func _label(title: String, x: int, y: int, w: int, size_px: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_CENTER, w, size_px, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("100f1c"))
	_label("ASHBOUND    /    CHARACTER GALLERY", 0, 29, 640, 15, Color("f5cc94"))
	var name_tag: String = Character.FPS.keys()[action]
	_label("%02d   ·   %s" % [action + 1, name_tag.to_upper()], 0, 55, 640, 17, Color.WHITE)
	for i in 4:
		var x := 86 + i * 156
		var tint: Color = Character.COLORS[Character.SHEETS.keys()[i]]
		draw_rect(Rect2(x - 75, 70, 150, 210), Color("1d192b"))
		for j in 17:
			draw_rect(Rect2(x - 71 + j * 2, 74 + j, 142 - j * 4, 131 - j), Color(tint, 0.014))
		for j in range(-4, 5):
			draw_line(Vector2(x + j * 14, 108 + abs(j) * 6), Vector2(x + j * 14, 203), Color(tint, 0.08), 2)
		draw_line(Vector2(x - 73, 206), Vector2(x + 73, 206), Color(tint, 0.5), 2)
		draw_rect(Rect2(x - 23, 203, 46, 3), Color("100e1a"))
		_label(NAMES[i], x - 75, 238, 150, 18, tint)
		var grade := (tier + i) % 5
		_label(TIERS[grade], x - 75, 263, 150, 14, Character.Gear.COLORS[grade])
