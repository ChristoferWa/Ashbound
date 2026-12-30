extends Node2D

const Art = preload("res://visuals/biomes/environment.gd")
const TYPES := ["combat","boss","treasure","secret"]
var art := Art.new()
var bar := HBoxContainer.new()
var id := 5
var variant := 0
var category := 0
var offset := 240.0

func _ready() -> void:
	add_child(art)
	add_child(bar)
	refresh()

func refresh() -> void:
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()
	for pair in [["‹", cycle.bind(-1)], [Art.IDS[id-1].capitalize(), cycle.bind(1)],
			["Room %d" % (variant+1), next_room], [TYPES[category], next_type],
			["←", pan.bind(-120)], ["→", pan.bind(120)]]:
		var button := Button.new()
		button.text = pair[0]
		button.custom_minimum_size = Vector2(46,40)
		button.pressed.connect(pair[1])
		bar.add_child(button)
	art.configure_room({"biome_id":id, "category":TYPES[category],
		"platforms":[Rect2(135,220,172,18),Rect2(375,165,96,18),
		Rect2(644,214,124,18),Rect2(832,154,126,18)]},variant,offset)

func cycle(step: int) -> void:
	id = wrapi(id + step,1,9)
	refresh()

func next_room() -> void:
	variant = (variant + 1) % 3
	refresh()

func next_type() -> void:
	category = (category + 1) % TYPES.size()
	refresh()

func pan(step: int) -> void:
	offset = clampf(offset + step,0,480)
	art.set_camera_x(offset)
