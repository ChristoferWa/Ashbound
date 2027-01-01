extends PanelContainer

const Item = preload("res://items/item.gd")
const LegacyVisual = preload("res://visuals/player_visual.gd")
const Accents = preload("res://ui/equipment_accents.gd")
var game
var mobile
var list := VBoxContainer.new()
var details := RichTextLabel.new()
var selected: Item
var confirm := false
var equip_button: Button
var discard_button: Button
var store_button: Button
var heading := Label.new()


func _button(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func mount(host) -> void:
	game = host
	mobile = game.get_node("Mobile")
	hide()
	mobile.add_child(self)
	var menu = mobile.get_node("Menu")
	var entry := _button(menu, "Inventory", open)
	entry.name = "Inventory"
	menu.move_child(entry, 1)
	var compare = mobile.get_node("Comparison")
	store_button = _button(compare, "Store in pack", _store)
	compare.move_child(store_button, 1)
	compare.visibility_changed.connect(_refresh_offer)
	mobile.get_node("Gear").visibility_changed.connect(_sync_visibility)
	get_viewport().size_changed.connect(_fit)
	# Character rigs render both finishes themselves. Only the original
	# player scene needs overlays on its attack and carry poses.
	if game.player_visual is LegacyVisual:
		for path in ["Facing/WeaponVisual", "Facing/Carry"]:
			var accent := Accents.new()
			accent.game = game
			accent.pose = game.player_visual.get_node(path)
			accent.pose.add_child(accent)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("141222")
	panel.border_color = Color("bb9159")
	panel.set_border_width_all(2)
	panel.set_content_margin_all(8)
	add_theme_stylebox_override("panel", panel)
	var body := VBoxContainer.new()
	add_child(body)
	var bar := HBoxContainer.new()
	body.add_child(bar)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_color_override("font_color", Color("f6cf8a"))
	bar.add_child(heading)
	var smith
	if game.get("field") != null:
		smith = preload("res://arsenal/blacksmith.gd").new()
		_button(bar, "Blacksmith", smith.open)
	_button(bar, "Back to pause", close)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 244
	columns.add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	details.bbcode_enabled = true
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(details)
	var actions := HBoxContainer.new()
	right.add_child(actions)
	equip_button = _button(actions, "Equip", _equip)
	discard_button = _button(actions, "Discard", _discard)
	if smith:
		smith.mount(game, self)


func _sync_visibility() -> void:
	if mobile.get_node("Gear").visible:
		hide()


func _fit() -> void:
	position = mobile.safe.position
	size = mobile.safe.size
	list.get_parent().custom_minimum_size.x = minf(244, size.x * .41)


func open() -> void:
	mobile.get_node("Menu").hide()
	_fit()
	show()
	_select(game.gear.current(Item.Slot.WEAPON))


func close() -> void:
	hide()
	mobile.pause_game()


func _refresh_offer() -> void:
	if not mobile.get_node("Comparison").visible:
		return
	var full: bool = game.gear.carried().size() >= game.gear.CAPACITY
	store_button.disabled = full
	store_button.text = "Pack full" if full else "Store in pack"
	mobile.get_node("Comparison/Take").disabled = full or game.attack_time > 0 or game.plunging


func _store() -> void:
	if game.store_nearby():
		mobile.resume()


func _equip() -> void:
	if game.gear.equip_carried(selected):
		_select(selected)


func _discard() -> void:
	if not confirm:
		confirm = true
		discard_button.text = "Confirm discard"
	elif game.gear.discard(selected):
		_select(game.gear.current(selected.slot))


func _row(item: Item, prefix: String) -> void:
	var button := _button(list, prefix + item.label(), _select.bind(item))
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_color_override("font_color", Accents.COLORS[item.rarity])
	if item == selected:
		button.self_modulate = Color("ffdb9c")


func _select(item: Item) -> void:
	selected = item
	confirm = false
	discard_button.text = "Discard"
	var gear = game.gear
	var carried = gear.carried()
	heading.text = "INVENTORY    %d / %d" % [carried.size(), gear.CAPACITY]
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	_row(gear.current(Item.Slot.WEAPON), "W  ")
	_row(gear.current(Item.Slot.SHIELD), "S  ")
	for candidate in carried:
		_row(candidate, "    ")
	var worn: bool = gear.current(item.slot) == item
	discard_button.disabled = worn
	equip_button.disabled = worn or game.attack_time > 0 or game.plunging
	equip_button.text = "Equipped" if worn else ("In attack" if equip_button.disabled else "Equip")
	var color: String = Accents.COLORS[item.rarity].to_html(false)
	var lines := PackedStringArray(["[color=#%s]%s[/color]" % [color, item.label()]])
	if not worn:
		var old = gear.current(item.slot)
		lines.append("vs " + old.label())
		for key in old.affixes:
			if key not in item.affixes and key not in gear.current(1 - item.slot).affixes:
				lines.append("[color=#f8ac92]Lose " + Item.EFFECTS[key].get_slice(" · ", 0) + "[/color]")
	var differences = gear.compare(item)
	for key in differences:
		var text := "%s  %.2f" % [key.capitalize(), item.stat(key)]
		if not worn:
			text += "  (%+.2f)" % differences[key]
		lines.append(text)
	if item.slot == Item.Slot.SHIELD:
		lines.append("Guard cooldown  %.2f s" % game.Arsenal.recovery(item))
	for key in item.modifiers:
		lines.append("  %+.2f %s" % [item.modifiers[key], key])
	for effect in item.affixes:
		lines.append(Item.EFFECTS[effect])
	var build = game.effects.build
	var stats = gear.stats(game.hp, game.effects.riposte, build.speed_factor())
	lines.append("[color=#f6cf8a]ACTIVE BUILD[/color]")
	lines.append("%.1f damage   %.2f/s   %.0f reach" % [stats.damage, stats.speed, stats.reach])
	lines.append("%.0f%% block   %+.1f%% mobility" % [stats.block, stats.mobility])
	for effect in gear.active_effects():
		if effect not in item.affixes or not worn:
			lines.append(Item.EFFECTS[effect])
	if game.hp <= 35 and "fury" in gear.active_effects():
		lines.append("Fury active")
	if build.charges:
		lines.append("Static Charge  %d/3" % build.charges)
	if build.embers:
		lines.append("Ember Strike  %d/3" % build.embers)
	for key in ["counterforce", "momentum"]:
		if not build.ready(key):
			lines.append("%s  %.1fs" % [key.capitalize(), build.timers[key]])
	if game.effects.riposte > 0:
		lines.append("Riposte  %.1fs" % game.effects.riposte)
	if game.effects.charged:
		lines.append("Tempest ready")
	if game.effects.recovery > 0:
		lines.append("Sanctuary  %.1fs" % game.effects.recovery)
	details.text = "\n".join(lines)
	details.scroll_to_line(0)
