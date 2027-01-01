extends CanvasLayer

const Ledger = preload("res://statistics/ledger.gd")
const Rooms = preload("res://rooms/catalog.gd")
const Registry = preload("res://enemies/expansion/registry.gd")
signal continue_run
signal new_run
signal dismissed
signal abandoned
var service
var content := VBoxContainer.new()
var modal := PanelContainer.new()
var at_home := false
var in_run := false
var notice := ""


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color("0d0b16fa")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("221f31")
	style.set_content_margin_all(10)
	style.border_color = Color("ba8953")
	style.set_border_width_all(2)
	modal.add_theme_stylebox_override("panel", style)
	modal.add_child(content)
	get_viewport().size_changed.connect(_fit)
	_fit()
	hide()


func _fit() -> void:
	var area := get_viewport().get_visible_rect()
	if OS.has_feature("mobile"):
		var screen := Rect2(DisplayServer.get_display_safe_area())
		var clipped := area.intersection(get_viewport().get_screen_transform().affine_inverse() * screen)
		if clipped.has_area():
			area = clipped
	modal.position = area.position + Vector2(8, 8)
	modal.size = area.size - Vector2(16, 16)


func _button(parent, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _page(title: String) -> VBoxContainer:
	at_home = false
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var header := Label.new()
	header.text = title
	header.add_theme_color_override("font_color", Color("f6ce86"))
	header.add_theme_font_size_override("font_size", 19)
	content.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	return rows


func _text(rows, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	rows.add_child(label)


func navigate_back() -> void:
	if not at_home:
		home()
	elif in_run:
		dismissed.emit()


func home() -> void:
	show()
	var rows := _page("THE ARCHIVIST")
	at_home = true
	if notice != "":
		_text(rows, notice)
	if service.settlement_pending():
		_text(rows, service.settlement_notice())
		if service.can_retry_settlement():
			_button(rows, "Try again", _save_result)
		return
	if not service._ready_to_save or not service.store.writable:
		_text(rows, "Saving unavailable. Reopen after checking storage. Existing files are preserved.")
		return
	_text(rows, "%d Ash Shards" % service.profile.ash_shards)
	if service.has_checkpoint():
		var entry: Dictionary = service.checkpoint
		var date := Time.get_datetime_string_from_unix_time(entry.time, true)
		_text(rows, "Biome %d  ·  %s  ·  %s UTC" % [entry.biome, Rooms.NAMES[entry.biome - 1], date])
		_text(rows, "Continue restarts unfinished fights from room entry. Health, loot and spending since entry rewind together. Cleared rooms keep their saved transactions.")
		var actions := HBoxContainer.new()
		rows.add_child(actions)
		if not in_run:
			_button(actions, "Continue Run", continue_run.emit)
		_button(actions, "Abandon run", _confirm)
	else:
		_button(rows, "Start run", new_run.emit)
	var tabs := HBoxContainer.new()
	content.add_child(tabs)
	_button(tabs, "Statistics", statistics)
	_button(tabs, "Bestiary", bestiary)
	if in_run:
		_button(tabs, "Back", dismissed.emit)


func _save_result() -> void:
	if service.save_profile():
		notice = "The result of your run was saved."
	home()


func _confirm() -> void:
	var rows := _page("ABANDON RUN?")
	_text(rows, "This permanently removes the checkpoint and all run gear and gold. Your profile remains.")
	_button(content, "Keep playing", home)
	_button(content, "Confirm abandon", _abandon)


func _abandon() -> void:
	if service.clear_checkpoint():
		in_run = false
		abandoned.emit()
	home()


func statistics() -> void:
	var rows := _page("LIFETIME STATISTICS")
	var stats: Dictionary = service.profile.statistics.duplicate(true)
	if service.has_checkpoint():
		Ledger.merge(stats, service.run_stats, "active")
	for key in Ledger.COUNTERS:
		var value := str(stats[key])
		if key.ends_with("_ms"):
			value = "%.1f min" % (stats[key] / 60000.0)
		_text(rows, "%s    %s" % [key.trim_suffix("_ms").capitalize(), value])
	_text(rows, "Secrets %d   •   Trials won %d" % [stats.get("secrets_found",0), stats.get("trials_won",0)])
	for category in stats.get("secret_categories", {}):
		_text(rows, category)
	_text(rows, "Weapon usage • attacks")
	for id in stats.weapon_usage:
		_text(rows, "%s    %d" % [id.capitalize(), stats.weapon_usage[id]])
	_text(rows, "Discovered items")
	for id in stats.discovered_items:
		_text(rows, id.capitalize())
	_button(content, "Back", home)


func bestiary() -> void:
	var rows := _page("BESTIARY   /   KILLS")
	var stats: Dictionary = service.profile.statistics.duplicate(true)
	if service.has_checkpoint():
		Ledger.merge(stats, service.run_stats, "active")
	for kind in range(Ledger.SPECIES.size()) + Ledger.BossKinds.IDS.keys():
		var id: String = Ledger.SPECIES[kind] if kind < Ledger.SPECIES.size() else Ledger.BossKinds.IDS[kind]
		if kind in [40,44]:
			_text(rows, "SOVEREIGNS" if kind == 40 else "MINIBOSSES")
		if kind in [0,4,7,10]:
			_text(rows, Registry.BIOMES[1 + int(kind >= 4) + int(kind >= 7) + int(kind >= 10)].name.to_upper())
		elif Ledger.EnemyKinds.ordinary(kind) and (kind - 13) % 4 == 0:
			_text(rows, Ledger.EnemyKinds.BIOMES[(kind - 13) / 4].capitalize().to_upper())
		_text(rows, "    %s   ·   %d" % [id.capitalize(), stats.bestiary[id]] if stats.bestiary.has(id) else "    Undiscovered")
	_button(content, "Back", home)
