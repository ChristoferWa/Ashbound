extends Node2D

enum Biome { CITADEL, SEWERS, WOODS, CRYPT }
const NAMES := ["citadel", "sewers", "woods", "crypt"]
const SPEEDS := [0.12, 0.47, 0.82, 1.0, 1.0]
const LIGHT := [Color("ff873d"), Color("a6ff46"), Color("ff75bc"), Color("60cbff")]
const FLICKER := [1, 3, 2, 4, 2, 3, 0, 2, 3, 1, 2]
# Citadel flame poses, bottom row first: [x offset, width] in world pixels.
const FLAME := [
	[[-4, 8], [-6, 12], [-6, 12], [-4, 10], [-4, 8], [-2, 6], [-2, 4], [0, 2]],
	[[-4, 8], [-6, 12], [-6, 10], [-6, 10], [-4, 8], [-4, 6], [-4, 2]],
	[[-4, 8], [-4, 10], [-6, 12], [-4, 10], [-2, 8], [0, 6], [0, 4], [2, 2], [2, 2]],
	[[-4, 8], [-6, 12], [-4, 10], [-4, 8], [-2, 6], [-2, 4], [-2, 2]],
]
const PROPS := "res://assets/third_party/gothicvania-cemetery/PNG/Environment/sliced-objects/"
const STATUE := preload(PROPS + "statue.png")
const TREE := preload(PROPS + "tree-2.png")
const CROSS := preload(PROPS + "stone-2.png")

@export_enum("Citadel", "Sewers", "Woods", "Crypt") var biome_id := 0
@export var width := 1120.0
@export var ground_y := 300.0
@export var platforms: Array[Rect2] = []
var layers: Array[Node2D] = []
var textures: Array[Texture2D] = []
var camera_x := 0.0
var frame := 0
var elapsed := 0.0
var glow := GradientTexture2D.new()

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	for i in SPEEDS.size():
		var layer := Node2D.new()
		layer.draw.connect(_paint.bind(layer, i))
		add_child(layer)
		layers.append(layer)
	get_viewport().size_changed.connect(_refresh)
	_refresh()

func configure(id: int, room_width: float, floor_y: float, ledges: Array[Rect2], offset := 0.0) -> void:
	assert(id >= 0 and id < NAMES.size() and room_width > 0)
	biome_id = id
	width = room_width
	ground_y = floor_y
	platforms = ledges.duplicate()
	camera_x = offset
	if is_node_ready():
		_refresh()

func _refresh() -> void:
	textures.clear()
	for part in ["sky", "mid", "near", "tile"]:
		textures.append(load("res://assets/biomes/%s_%s.png" % [NAMES[biome_id], part]))
	set_camera_x(camera_x)
	for layer in layers:
		layer.queue_redraw()

func set_platforms(ledges: Array[Rect2]) -> void:
	platforms = ledges.duplicate()
	if not layers.is_empty():
		layers.back().queue_redraw()

func set_camera_x(offset: float) -> void:
	camera_x = offset
	for i in layers.size():
		layers[i].position.x = -roundf(offset * SPEEDS[i])

# Pin the sky to the viewport while walkable tiles stay in world space.
func set_camera_y(offset: float) -> void:
	for i in mini(3, layers.size()):
		layers[i].position.y = roundf(offset * (1.0 - i * .24))

func _process(delta: float) -> void:
	elapsed += delta
	var next := int(elapsed * 12)
	if next != frame:
		frame = next
		layers[3].queue_redraw()

func _paint(layer: Node2D, index: int) -> void:
	# Visible world size. The parent carries the camera zoom.
	var view := get_viewport_rect().size / get_global_transform().get_scale()
	var y := roundi(ground_y)
	if index < 3:
		var span: float = view.x + maxf(0, width - view.x) * SPEEDS[index]
		if index == 0:
			layer.draw_rect(Rect2(0, 0, ceilf(span), view.y), Color("10101f"))
		for x in range(0, ceili(span), 640):
			layer.draw_texture_rect(textures[index], Rect2(x, y - 300, 640, 300), false)
			if index == 0 and biome_id == Biome.CITADEL:
				# Continue the pinned sky below its base while the camera climbs.
				layer.draw_texture_rect_region(textures[0], Rect2(x, y, 640, view.y),
					Rect2(0, 149, 320, 1))
			if index == 2:
				match biome_id:
					Biome.CITADEL:
						layer.draw_texture(STATUE, Vector2(x + 374, y - 75), Color("ac8992"))
					Biome.WOODS:
						layer.draw_texture(TREE, Vector2(x + 273, y - 117), Color("765387"))
					Biome.CRYPT:
						layer.draw_texture(CROSS, Vector2(x + 262, y - 40), Color("84ace0"))
	elif index == 3:
		if biome_id == Biome.CITADEL:
			_citadel_fog(layer, y, view.x)
		_effects(layer, y, view.x)
	else:
		_surface(layer, Rect2(0, y, width, maxf(180, view.y - y)))
		for rect in platforms:
			_surface(layer, rect)

func _surface(layer: Node2D, rect: Rect2) -> void:
	var first := rect.position.round()
	var size := rect.end.round() - first
	if size.x <= 0 or size.y <= 0:
		return
	if size.y >= 4:
		layer.draw_rect(Rect2(first - Vector2(0, 1), Vector2(size.x, 1)), Color("160f23"))
	# Clip the final tile at the actual right and bottom edges.
	for x in range(0, int(size.x), 128):
		var w := minf(128, size.x - x)
		var y := 0.0
		while y < size.y:
			var source_y := 0 if y == 0 else 16
			var h := minf(96 - source_y, size.y - y)
			layer.draw_texture_rect_region(textures[3], Rect2(first + Vector2(x, y), Vector2(w, h)),
				Rect2(0, source_y / 2.0, w / 2.0, h / 2.0))
			y += h

func _effects(layer: Node2D, floor_px: int, viewport_width: float) -> void:
	var tint: Color = LIGHT[biome_id]
	var left := maxi(0, floori((camera_x - 80) / 202))
	var right := mini(ceili(width / 202), ceili((camera_x + viewport_width + 80) / 202))
	for i in range(left, right):
		var pos := Vector2(76 + i * 202, floor_px - 50)
		var pulse := (frame + i * 7) % 5
		if biome_id == Biome.SEWERS:
			pos.y += 14
			layer.draw_rect(Rect2(pos.x - 20, pos.y + pulse, 28, 2), tint)
		elif biome_id == Biome.WOODS:
			pos.y -= 24 + roundf(11 * sin(frame * 0.16 + i))
			layer.draw_rect(Rect2(pos.x - 2, pos.y - 2, 4, 4), Color.WHITE)
			layer.draw_rect(Rect2(pos.x - 70 + pulse, pos.y + 32, 145, 6), Color("e1b4e01f"))
		elif biome_id == Biome.CITADEL:
			_citadel_torch(layer, pos, frame + i * 7)
			pulse = FLICKER[((frame >> 1) + i * 5) % FLICKER.size()]
		else:
			layer.draw_rect(Rect2(pos.x - 3, pos.y, 6, 50), Color("20192a"))
			layer.draw_rect(Rect2(pos.x - 9, pos.y, 18, 5), Color("745462"))
			layer.draw_rect(Rect2(pos.x - 5, pos.y - 10 - pulse, 10, 10 + pulse), tint)
			layer.draw_rect(Rect2(pos.x - 2 + pulse % 3, pos.y - 8, 4, 8), Color.WHITE)
		var radius := 54 + pulse * 2
		layer.draw_texture_rect(glow, Rect2(pos - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(tint, 0.38))
		for j in 13:
			var age := (frame * (1 + j % 3) + j * 37 + i * 29) % 160
			var x := i * 202 + (j * 73 + i * 31) % 202 + roundi(6 * sin((age + j) * 0.12))
			var y := floor_px - age
			match biome_id:
				Biome.SEWERS: y = floor_px - 6 - age % 42
				Biome.WOODS: y = floor_px - 220 + age
				Biome.CRYPT: y -= 56
			if biome_id == Biome.CITADEL and j % 3 == 0:
				# Falling ash between the rising embers.
				layer.draw_rect(Rect2(x, floor_px - 160 + age, 2, 2), Color("c9a0a0", 0.5 * sin(PI * age / 160.0)))
				continue
			layer.draw_rect(Rect2(x, y, 2, 2), Color(tint, 0.65))

# Purely visual and driven by `frame`, so it stops with the paused tree.
func _citadel_torch(layer: Node2D, pos: Vector2, beat: int) -> void:
	layer.draw_rect(Rect2(pos.x - 2, pos.y + 4, 4, 46), Color("20192a"))
	layer.draw_rect(Rect2(pos.x - 2, pos.y + 4, 1, 46), Color("4b3049"))
	layer.draw_rect(Rect2(pos.x - 6, pos.y + 46, 12, 4), Color("20192a"))
	layer.draw_rect(Rect2(pos.x - 8, pos.y, 16, 2), Color("8a5664"))
	layer.draw_rect(Rect2(pos.x - 6, pos.y + 2, 12, 4), Color("39243f"))
	var rows: Array = FLAME[(beat >> 1) % FLAME.size()]
	for k in rows.size():
		var row: Array = rows[k]
		var y := pos.y - 2 * (k + 1)
		layer.draw_rect(Rect2(pos.x + row[0], y, row[1], 2), LIGHT[Biome.CITADEL])
		if row[1] > 4 and k < 6:
			layer.draw_rect(Rect2(pos.x + row[0] + 2, y, row[1] - 4, 2), Color("ffd49a") if k > 2 else Color("fff0c8"))

# Short drifting strips near the floor, three per torch interval.
func _citadel_fog(layer: Node2D, floor_px: int, viewport_width: float) -> void:
	# Include the previous cell even at maximum drift and strip length.
	var first := floori((camera_x - 180.0) / 202.0)
	var last := ceili((camera_x + viewport_width + 120.0) / 202.0)
	for i in range(first, last):
		for j in 3:
			var age := posmod(frame + i * 149 + j * 173, 480)
			var fade := sin(PI * age / 480.0)
			var length := 64 + posmod(i * 37 + j * 41, 32)
			var x := i * 202 + j * 67 + floori(age / 8.0) * 2
			var y := floor_px - 8 - j * 10
			layer.draw_rect(Rect2(x, y, length, 4), Color("b46b78", 0.20 * fade))
			layer.draw_rect(Rect2(x + 12, y - 2, length - 32, 2), Color("b46b78", 0.13 * fade))
