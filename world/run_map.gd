extends Control

const Run = preload("res://world/run.gd")
const GOLD := Color("f6c578")
const JADE := Color("80e1bd")
const MUTED := Color("aba5bc")
const INK := Color("171421")
const DANGER := Color("ffac93")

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

func _label(kind: String) -> String:
	return "Passage" if kind == "secret" else kind.capitalize()

func refresh() -> void:
	for button in buttons:
		button.disabled = true
		button.queue_free()
	buttons.clear()
	var choices := run.destinations()
	for i in choices.size():
		var target: Dictionary = choices[i]
		var button := Button.new()
		var title: String = Run.Catalog.NAMES[target.biome_id - 1].trim_prefix("The ")
		button.text = "%s\n%s  ·  %s risk" % [title, _label(target.encounter_type), target.risk]
		if target.risk == "Safe":
			button.text = "%s\n%s  ·  Safe" % [title, _label(target.encounter_type)]
		button.add_theme_font_size_override("font_size", 15)
		button.add_theme_color_override("font_color", DANGER if target.risk in ["High","Extreme"] else JADE)
		var width := minf(296, (size.x - 42) / choices.size())
		button.size = Vector2(width, 62)
		button.position = Vector2(size.x / 2 + (i - choices.size() * 0.5) * (width + 10) + 5, size.y - 78)
		button.pressed.connect(route_selected.emit.bind(target.node))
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
	var mid := size.x / 2
	var stage := run.progression_depth()
	for i in 4:
		var x := size.x * (i + 0.5) / 4
		var tint := GOLD if i + 1 == stage else (JADE if i + 1 < stage else MUTED)
		_text(Vector2(x, 23), "ACT %d" % (i + 1), 13, tint)
		draw_line(Vector2(x - 56, 34), Vector2(x + 56, 34), tint, 2)
	_text(Vector2(mid, 62), Run.Catalog.NAMES[run.biome_id() - 1], 19, GOLD)
	_text(Vector2(mid, 83), run.room().room_id.capitalize(), 14, MUTED)
	if run.graph[run.current].depth == -1:
		_text(Vector2(mid, 150), "The road divides", 18, JADE)
		_text(Vector2(mid, 177), "Choose one region per act.", 15, MUTED)
	else:
		_draw_region()
	var status := "Choose your route" if run.resolved else "Clear the room to unlock exits"
	if run.finished:
		status = "Run complete"
	_text(Vector2(mid, size.y - 96), status, 15, JADE)

func _draw_region() -> void:
	var positions := {}
	var columns := 6 if run.world_version == Run.LEGACY else 7
	var choices := run.routes()
	var lanes := {}
	for i in run.graph.size():
		var node: Dictionary = run.graph[i]
		if node.room.biome_id != run.biome_id() or node.depth < 0:
			continue
		var y := (size.y - 30) * 0.5
		if lanes.has(node.depth):
			positions[lanes[node.depth]].y -= 40
			y += 40
		lanes[node.depth] = i
		positions[i] = Vector2((node.depth + 0.5) * size.x / columns, y)
	for i in positions:
		for dest in run.graph[i].next:
			if not positions.has(dest):
				continue
			var active: bool = (i == run.current and dest in choices) or (i in run.history and dest in run.history)
			var path := PackedVector2Array([positions[i], positions[dest]])
			if run.world_version == Run.LEGACY and run.graph[dest].depth - run.graph[i].depth > 1:
				path.insert(1, positions[i + 1] - Vector2(0, 60))
			draw_polyline(path, JADE if active else Color("575064"), 2, true)
	for i in positions:
		var point: Vector2 = positions[i]
		var tint := GOLD if i == run.current else (JADE if i in choices or i in run.history else MUTED)
		var box := Rect2(point - Vector2(39, 16), Vector2(78, 32))
		draw_rect(box, Color("282337"))
		draw_rect(box, tint, false, 2 if i == run.current else 1)
		_text(point + Vector2(0, 5), _label(run.graph[i].room.encounter_type), 12, tint)
