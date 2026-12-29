extends PanelContainer

signal dismiss
signal chosen(id: String)
const GOLD := Color("ffcd81")

func style(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_content_margin_all(6)
	return box

func _ready() -> void:
	add_theme_stylebox_override("panel", style(Color("181422"), Color("d09458")))
	$Body/Top/Close.pressed.connect(dismiss.emit)
	$Body/Top/Close.add_theme_stylebox_override("normal", style(Color("392635"), Color("926047")))
	$Body/Top/Close.add_theme_color_override("font_color", GOLD)

func fit(safe: Rect2) -> void:
	size = (safe.size - Vector2(24, 24)).min(Vector2(452, 302))
	position = (safe.get_center() - size / 2).round()

func present(title: String, hint: String, rows: Array, state: Dictionary, message: String) -> void:
	$Body/Top/Title.text = title
	$Body/Top/Title.add_theme_color_override("font_color", {
		"Alchemist": Color("86e6cf"), "Relic Keeper": Color("dfaeff"),
		"Gatekeeper": Color("aedaff")}.get(title, GOLD))
	$Body/Top/Balance.text = state.balance
	$Body/Hint.text = message if message else hint
	$Body/Footer.text = "PREVIEW   /   Nothing is saved" if state.preview else ""
	var list := $Body/Scroll/List
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for entry in rows:
		var button := Button.new()
		button.custom_minimum_size.y = 46
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = not entry.enabled
		for mode in ["normal", "disabled", "hover", "pressed"]:
			var fill := Color("30273a") if mode in ["normal", "disabled"] else Color("503442")
			button.add_theme_stylebox_override(mode, style(fill, Color("594052")))
		var line := HBoxContainer.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(line)
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		line.offset_left = 10
		line.offset_right = -10
		for field in ["title", "detail"]:
			var label := Label.new()
			label.text = entry[field]
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", 14)
			if field == "detail":
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				label.modulate = GOLD if entry.enabled else Color("d3bdcc")
			line.add_child(label)
			label.minimum_size_changed.connect(_grow.bind(button, line))
		button.pressed.connect(chosen.emit.bind(entry.id))
		list.add_child(button)
	$Body/Scroll.scroll_vertical = 0
	show()

func _grow(button: Button, line: HBoxContainer) -> void:
	button.custom_minimum_size.y = maxf(46, line.get_combined_minimum_size().y + 10)
