extends "res://world/campaign.gd"

# A self-contained encounter fixture using the real campaign and save hooks.
# Encode both choices in the seed so a fresh instance can replay the room.
const Roster = preload("registry.gd")
var selected := 13
var elite_index := 0
var title: Button
var modifier: Button


func _ready() -> void:
	super._ready()
	var strip := HBoxContainer.new()
	strip.position = Vector2(102, 52)
	$Mobile.add_child(strip)
	for label in ["<", "Replay", "Normal", ">"]:
		var button := Button.new()
		button.text = label
		button.custom_minimum_size = Vector2(44, 44)
		button.add_theme_font_size_override("font_size", 13)
		strip.add_child(button)
		match label:
			"<": button.pressed.connect(_choose.bind(-1, 0))
			">": button.pressed.connect(_choose.bind(1, 0))
			"Replay":
				title = button
				title.custom_minimum_size.x = 185
				title.pressed.connect(_choose.bind(0, 0))
			"Normal":
				modifier = button
				modifier.custom_minimum_size.x = 130
				modifier.pressed.connect(_choose.bind(0, 1))
	_choose(0, 0)


func _choose(offset: int, step: int) -> void:
	selected = 13 + posmod(selected - 13 + offset, 16)
	elite_index = posmod(elite_index + step, 7)
	start_run(16 * elite_index + selected - 13)


func reset_game() -> void:
	_choose(0, 0)


func load_room() -> void:
	selected = 13 + posmod(campaign.run_seed, 16)
	elite_index = posmod(campaign.run_seed / 16, 7)
	var affix: String = "" if elite_index == 0 else Roster.MODIFIERS[elite_index - 1]
	var unit := {"position":Vector2(385, GROUND), "kind":selected,
		"rank":"normal" if affix == "" else "elite", "modifier":affix, "depth":12}
	campaign.graph[campaign.current].room.enemies = [unit]
	super.load_room()
	if not title:
		return
	title.text = Roster.Kinds.SPECIES[selected].capitalize()
	modifier.text = affix.capitalize() if affix != "" else "Normal"
