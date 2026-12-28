extends Control

const Run = preload("res://world/run.gd")
const GOLD := Color("f6c578")
const JADE := Color("80e1bd")
const MUTED := Color("aba5bc")
const INK := Color("171421")
const ACCENTS := [Color("e9ab70"), Color("62cbbd"), Color("d48167"), Color("b497ea")]

signal route_selected(destination: int)
var run: Run
var buttons := []

func bind(model: Run) -> void:
	if run:
		run.routes_changed.disconnect(refresh)
	run = model
	run.routes_changed.connect(refresh)
	refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and run:
		refresh()

func refresh() -> void:
	for button in buttons:
		button.queue_free()
	buttons.clear()
	var choices := run.routes()
	for i in choices.size():
		var target: int = choices[i]
		var room: Dictionary = run.graph[target].room
		var button := Button.new()
		button.text = "%s   ·   %s" % [room.encounter_type.capitalize(), room.room_id.capitalize()]
		button.add_theme_font_size_override("font_size", 14)
		button.size = Vector2(260, 42)
		button.position = Vector2(size.x / 2 - choices.size() * 135 + i * 270 + 5, size.y - 56)
		button.pressed.connect(route_selected.emit.bind(target))
		add_child(button)
		buttons.append(button)
	queue_redraw()

func _text(point: Vector2, value: String, pixels: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, point - Vector2(150, 0), value,
		HORIZONTAL_ALIGNMENT_CENTER, 300, pixels, color)

func _draw() -> void:
	if not run:
		return
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var biome := run.biome_id()
	var mid := size.x / 2
	var accent: Color = ACCENTS[biome - 1]
	for i in 4:
		var x := size.x * (i + 0.5) / 4
		var tint := accent if i + 1 == biome else (JADE if i + 1 < biome else MUTED)
		_text(Vector2(x, 23), "%d  %s" % [i + 1, Run.Catalog.NAMES[i].trim_prefix("The ")], 13, tint)
		draw_line(Vector2(x - 64, 34), Vector2(x + 64, 34), tint, 2)
	_text(Vector2(mid, 67), run.room().room_id.capitalize(), 22, GOLD)
	var positions := {}
	for i in run.graph.size():
		var node: Dictionary = run.graph[i]
		if node.room.biome_id != biome:
			continue
		var y := size.y * 0.46
		if node.depth in [1, 2]:
			y += -45 if run.graph[i - 1].depth != node.depth else 45
		positions[i] = Vector2((node.depth + 0.5) * size.x / 6, y)
	for i in positions:
		for dest in run.graph[i].next:
			if not positions.has(dest):
				continue
			var active: bool = (i == run.current and dest in run.routes()) or (
				i in run.history and dest in run.history)
			var color := JADE if active else Color("575064")
			var path := PackedVector2Array([positions[i], positions[dest]])
			if run.graph[dest].depth - run.graph[i].depth > 1:
				path.insert(1, positions[i + 1] - Vector2(0, 64))
			draw_polyline(path, color, 2, true)
	for i in positions:
		var point: Vector2 = positions[i]
		var tint := GOLD if i == run.current else (
			JADE if i in run.routes() or i in run.history else MUTED)
		draw_rect(Rect2(point - Vector2(44, 16), Vector2(88, 32)), Color("282337"))
		draw_rect(Rect2(point - Vector2(44, 16), Vector2(88, 32)), tint, 2 if i == run.current else 1)
		_text(point + Vector2(0, 5), run.graph[i].room.encounter_type.capitalize(), 13, tint)
		if i == run.current:
			_text(point - Vector2(0, 23), "YOU", 11, GOLD)
	var status := "Choose your route" if run.resolved else "Resolve the encounter to unlock routes"
	if run.finished:
		status = "Run complete"
	_text(Vector2(mid, size.y - 82), status, 15, JADE)
