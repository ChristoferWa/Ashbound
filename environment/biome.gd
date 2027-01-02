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
# Masonry and pipe rows at the top of mid and near that repeat upward when the
# camera climbs: [mid rows, near rows, mid repeats, near repeats]. 0 = open top.
const CAPS := [[0, 0, 0, 0], [16, 18, 3, 5], [0, 0, 0, 0], [16, 20, 3, 5]]
const LEAF_TINT := [Color("a3253f"), Color("c23a47"), Color("7f1b39")]
# Sewer wall openings cut into sewers_tile.png, in world pixels from the tile origin.
const OUTLET := Rect2(58, 34, 38, 62)
const CHANNEL := 96.0
# Keep water under the transparent tiles between 12 Hz redraws and on camera cuts.
const FLOW_MARGIN := 128.0
var _flow_origin := 0.0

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
	if biome_id == Biome.SEWERS and layers.size() > 3 and absf(offset - _flow_origin) >= FLOW_MARGIN:
		layers[3].queue_redraw()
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
			if index == 0:
				# Continue the pinned sky below its base while the camera climbs.
				layer.draw_texture_rect_region(textures[0], Rect2(x, y, 640, view.y),
					Rect2(0, 149, 320, 1))
			elif biome_id != Biome.CITADEL:
				_extend(layer, index, x, y)
			if index == 2 and biome_id == Biome.CITADEL:
				layer.draw_texture(STATUE, Vector2(x + 374, y - 75), Color("ac8992"))
	elif index == 3:
		if biome_id == Biome.CITADEL:
			_citadel_fog(layer, y, view.x)
		elif biome_id == Biome.SEWERS:
			_sewer_channel(layer, y, view)
		_effects(layer, y, view.x)
	else:
		# The sewer wall stops at the channel that the effects layer animates.
		var depth := CHANNEL if biome_id == Biome.SEWERS else maxf(180, view.y - y)
		_surface(layer, Rect2(0, y, width, depth))
		for rect in platforms:
			if biome_id == Biome.SEWERS and rect.size.y > OUTLET.position.y:
				layer.draw_rect(rect, Color("080f12"))
			_surface(layer, rect)

# Static continuation above and below the 150 art rows for high camera positions.
func _extend(layer: Node2D, index: int, x: int, y: int) -> void:
	var caps: Array = CAPS[biome_id]
	var rows: int = caps[index - 1]
	for k in int(caps[index + 1]):
		layer.draw_texture_rect_region(textures[index], Rect2(x, y - 300 - rows * 2 * (k + 1), 640, rows * 2),
			Rect2(0, 0, 320, rows))
	layer.draw_texture_rect_region(textures[index], Rect2(x, y, 640, 96), Rect2(0, 149, 320, 1))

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
		match biome_id:
			Biome.SEWERS:
				_sewer_cell(layer, i, floor_px)
				continue
			Biome.WOODS:
				_woods_cell(layer, i, floor_px)
				continue
			Biome.CRYPT:
				_crypt_cell(layer, i, floor_px)
				continue
		var pos := Vector2(76 + i * 202, floor_px - 50)
		_citadel_torch(layer, pos, frame + i * 7)
		var pulse: int = FLICKER[((frame >> 1) + i * 5) % FLICKER.size()]
		_halo(layer, pos, 54 + pulse * 2, Color(tint, 0.38))
		for j in 13:
			var age := (frame * (1 + j % 3) + j * 37 + i * 29) % 160
			var x := i * 202 + (j * 73 + i * 31) % 202 + roundi(6 * sin((age + j) * 0.12))
			var y := floor_px - age
			if j % 3 == 0:
				# Falling ash between the rising embers.
				layer.draw_rect(Rect2(x, floor_px - 160 + age, 2, 2), Color("c9a0a0", 0.5 * sin(PI * age / 160.0)))
				continue
			layer.draw_rect(Rect2(x, y, 2, 2), Color(tint, 0.65))

func _halo(layer: Node2D, center: Vector2, radius: float, tint: Color) -> void:
	layer.draw_texture_rect(glow, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)

# Caged lamp on a copper standpipe, falling drips and glints on the wet floor.
func _sewer_cell(layer: Node2D, i: int, floor_px: int) -> void:
	var x := 64 + i * 202
	var y := floor_px - 72
	var beat: int = FLICKER[((frame >> 1) + i * 5) % FLICKER.size()]
	# A short brown-out now and then, offset per lamp.
	if (frame + i * 61) % 148 < 5:
		beat = -4
	layer.draw_rect(Rect2(x - 2, y, 6, 72), Color("150c10"))
	layer.draw_rect(Rect2(x, y, 2, 72), Color("894526"))
	layer.draw_rect(Rect2(x - 4, y + 28, 10, 4), Color("64301f"))
	layer.draw_rect(Rect2(x - 6, y + 66, 14, 6), Color("431e18"))
	layer.draw_rect(Rect2(x - 6, y + 66, 14, 2), Color("ad5f31"))
	layer.draw_rect(Rect2(x - 2, y - 4, 20, 6), Color("150c10"))
	layer.draw_rect(Rect2(x, y - 2, 16, 2), Color("ad5f31"))
	layer.draw_rect(Rect2(x + 14, y + 2, 2, 4), Color("64301f"))
	layer.draw_rect(Rect2(x + 10, y + 6, 10, 2), Color("ad5f31"))
	layer.draw_rect(Rect2(x + 8, y + 8, 14, 2), Color("431e18"))
	layer.draw_rect(Rect2(x + 8, y + 10, 14, 14), Color("2a1414"))
	layer.draw_rect(Rect2(x + 10, y + 10, 10, 12), Color("7a4318") if beat < 0 else Color("e89a2c"))
	if beat >= 0:
		layer.draw_rect(Rect2(x + 12, y + 12, 6, 8), Color("ffe08a") if beat > 1 else Color("f7c254"))
	layer.draw_rect(Rect2(x + 14, y + 10, 2, 14), Color("64301f"))
	layer.draw_rect(Rect2(x + 10, y + 24, 10, 2), Color("64301f"))
	_halo(layer, Vector2(x + 15, y + 16), 46 + beat * 2, Color("ffa23a", 0.30 + beat * 0.02))
	for j in 4:
		# Accelerating drop, then a four-tick splash where it meets the floor.
		var age := (frame + i * 53 + j * 31) % (46 + j * 9)
		var drop_x := i * 202 + (j * 57 + i * 31 + 22) % 202
		var fall := 210 - j * 17 - age * age
		if fall > 4:
			layer.draw_rect(Rect2(drop_x, floor_px - fall, 2, mini(4 + (age >> 1), fall)), Color("8fd0a4", 0.55))
		else:
			var ring := age - ceili(sqrt(206.0 - j * 17))
			if ring < 4:
				var fade := 0.5 - ring * 0.11
				layer.draw_rect(Rect2(drop_x - 4 - ring * 4, floor_px - 2, 10 + ring * 8, 2), Color("8fd0a4", fade * 0.6))
				layer.draw_rect(Rect2(drop_x - 4 - ring * 2, floor_px - 4 - ring * 2, 2, 2), Color("bfe8b8", fade))
				layer.draw_rect(Rect2(drop_x + 4 + ring * 2, floor_px - 4 - ring * 2, 2, 2), Color("bfe8b8", fade))
	for j in 4:
		var phase := (frame + j * 23 + i * 17) % 64
		var length := 8 + (j * 7 + i * 5) % 5 * 4
		layer.draw_rect(Rect2(i * 202 + (j * 51 + i * 37) % 196 + (phase >> 4) * 2, floor_px - 6 - j % 3 * 4, length, 2),
			Color("7cc79a", 0.26 * sin(PI * phase / 64.0)))

# Animated flow seen through the cut-out tile openings, and the channel below.
# Entirely under the walkable line. Opaque, so nothing behind it bleeds through.
func _sewer_channel(layer: Node2D, floor_px: int, view: Vector2) -> void:
	_flow_origin = camera_x
	var top := floor_px + int(CHANNEL)
	var begin := maxf(0, floorf(camera_x) - FLOW_MARGIN)
	var end := minf(width, ceilf(camera_x + view.x) + FLOW_MARGIN)
	if end <= begin:
		return
	layer.draw_rect(Rect2(begin, top, end - begin, maxf(84, view.y - top)), Color("0a2426"))
	layer.draw_rect(Rect2(begin, top, end - begin, 2), Color("3d7f62"))
	layer.draw_rect(Rect2(begin, top + 2, end - begin, 6), Color("164642"))
	layer.draw_rect(Rect2(begin, top + 8, end - begin, 8), Color("103634"))
	var first := maxi(0, floori(begin / 128.0))
	var last := mini(ceili(width / 128), ceili(end / 128.0))
	for i in range(first, last):
		var x := i * 128
		var mouth := Rect2(x + OUTLET.position.x, floor_px + OUTLET.position.y,
			minf(OUTLET.size.x, width - x - OUTLET.position.x), OUTLET.size.y)
		if mouth.size.x > 0:
			layer.draw_rect(mouth, Color("050b0e"))
		if mouth.size.x == OUTLET.size.x:
			layer.draw_rect(Rect2(x + 60, floor_px + 46, 34, 2), Color("10262a"))
			layer.draw_rect(Rect2(x + 60, floor_px + 62, 34, 2), Color("0c1d21"))
			if i % 2 == 0:
				_outflow(layer, x + 66, floor_px + 48, i)
			else:
				# Dry outlet: a thread of water and a slow drop.
				layer.draw_rect(Rect2(x + 76, floor_px + 44, 2, 52), Color("2c6b52", 0.7))
				layer.draw_rect(Rect2(x + 76, floor_px + 44 + (frame * 4 + i * 19) % 48, 2, 4), Color("9fd08a"))
		for j in 6:
			var phase := (frame + j * 19 + i * 31) % 72
			var length := 6 + (j * 5 + i * 3) % 5 * 4
			var dash := x + (j * 43 + i * 29) % 120 + (phase >> 4) * 2
			layer.draw_rect(Rect2(dash, top + 4 + j * 5, minf(length, maxf(0, width - dash)), 2),
				Color("5fae7c", 0.5 * sin(PI * phase / 72.0)))

func _outflow(layer: Node2D, x: int, y: int, i: int) -> void:
	# The stream leaves the dark pipe on the left and bends over the sill.
	layer.draw_rect(Rect2(x - 6, y + 2, 16, 2), Color("37783a"))
	layer.draw_rect(Rect2(x - 4, y + 4, 22, 2), Color("8cb83c"))
	layer.draw_rect(Rect2(x - 2, y + 6, 24, 2), Color("5f9c40"))
	layer.draw_rect(Rect2(x, y + 8, 24, 40), Color("1f4f30"))
	layer.draw_rect(Rect2(x + 4, y + 8, 16, 40), Color("2f6d38"))
	for j in 6:
		var drop := (frame * 4 + j * 17 + i * 11) % 40
		layer.draw_rect(Rect2(x + j * 4, y + 8 + drop, 2, mini(8 + j % 3 * 4, 40 - drop)),
			Color("a5cf58") if j % 3 == 1 else Color("5f9c40"))
	# Foam flecks and the broken reflection under the fall.
	for j in 5:
		var kick := (frame + j * 3) % 4
		layer.draw_rect(Rect2(x - 6 + j * 8 + kick % 2 * 2, y + 46 - kick * 2, 4, 2), Color("c3e07a", 0.8 - kick * 0.15))
		layer.draw_rect(Rect2(x - 2 + j + (frame + j * 3) % 5, y + 52 + j * 6, 24 - j * 3, 2), Color("7fb04a", 0.6 - j * 0.1))

# Tumbling leaves that settle and fade, pale moths and a low violet haze.
func _woods_cell(layer: Node2D, i: int, floor_px: int) -> void:
	for j in 2:
		var drift := (frame + i * 149 + j * 173) % 480
		var length := 72 + (i * 37 + j * 41) % 40
		layer.draw_rect(Rect2(i * 202 + j * 101 - 30 + (drift >> 3) * 2, floor_px - 8 - j * 10, length, 4),
			Color("b48fc0", 0.13 * sin(PI * drift / 480.0)))
	for j in 7:
		var age := (frame + j * 47 + i * 29) % 128
		var fall := mini(age, 106)
		var x := i * 202 + (j * 73 + i * 31) % 202 + roundi(7 * sin(fall * 0.11 + j)) * 2
		var y := floor_px - 214 + fall * 2
		var tint: Color = LEAF_TINT[(i + j) % LEAF_TINT.size()]
		tint.a = age / 9.0 if age < 8 else minf(0.9, (128 - age) / 16.0)
		var pose := (fall >> 2) % 4 if age < 106 else 0
		match pose:
			0:
				layer.draw_rect(Rect2(x - 2, y, 6, 2), tint)
			1:
				layer.draw_rect(Rect2(x - 2, y + 2, 4, 2), tint)
				layer.draw_rect(Rect2(x + 2, y, 2, 2), tint)
			2:
				layer.draw_rect(Rect2(x, y - 2, 2, 6), tint)
			3:
				layer.draw_rect(Rect2(x - 2, y - 2, 2, 2), tint)
				layer.draw_rect(Rect2(x, y, 4, 2), tint)
	for j in 2:
		var beat := frame + i * 41 + j * 97
		var at := Vector2(i * 202 + 58 + j * 104 + roundi(13 * sin(beat * 0.045)) * 2,
			floor_px - 84 - j * 38 + roundi(7 * sin(beat * 0.083 + j)) * 2)
		_halo(layer, at, 20 + ((beat % 24) >> 3), Color("ff9ccb", 0.34))
		layer.draw_rect(Rect2(at.x - 1, at.y - 2, 2, 6), Color("ffe9f4"))
		if beat % 4 < 2:
			layer.draw_rect(Rect2(at.x - 7, at.y - 4, 4, 4), Color("ffc4e0"))
			layer.draw_rect(Rect2(at.x + 3, at.y - 4, 4, 4), Color("ffc4e0"))
			layer.draw_rect(Rect2(at.x - 3, at.y - 2, 6, 2), Color("ffe9f4"))
		else:
			layer.draw_rect(Rect2(at.x - 5, at.y, 4, 2), Color("ffc4e0"))
			layer.draw_rect(Rect2(at.x + 1, at.y, 4, 2), Color("ffc4e0"))

# Gilded brazier with a spectral flame, low mist and dust hanging in the light.
func _crypt_cell(layer: Node2D, i: int, floor_px: int) -> void:
	var x := 76 + i * 202
	var y := floor_px - 56
	layer.draw_rect(Rect2(x - 4, y + 10, 8, 40), Color("0a1326"))
	layer.draw_rect(Rect2(x - 2, y + 10, 2, 40), Color("6f4a26"))
	layer.draw_rect(Rect2(x, y + 10, 2, 40), Color("33261f"))
	layer.draw_rect(Rect2(x - 4, y + 26, 8, 2), Color("bd9042"))
	layer.draw_rect(Rect2(x - 8, y + 50, 16, 2), Color("966a30"))
	layer.draw_rect(Rect2(x - 10, y + 52, 20, 4), Color("2a1c1c"))
	layer.draw_rect(Rect2(x - 12, y, 24, 2), Color("bd9042"))
	layer.draw_rect(Rect2(x - 10, y + 2, 20, 4), Color("4a3120"))
	layer.draw_rect(Rect2(x - 8, y + 2, 4, 2), Color("966a30"))
	layer.draw_rect(Rect2(x - 6, y + 6, 12, 4), Color("2a1c1c"))
	var rows: Array = FLAME[((frame + i * 7) >> 1) % FLAME.size()]
	for k in rows.size():
		var row: Array = rows[k]
		layer.draw_rect(Rect2(x + row[0], y - 2 * (k + 1), row[1], 2), Color("2fa9b0") if k < 5 else Color("1c7f8e"))
		if row[1] > 4 and k < 6:
			layer.draw_rect(Rect2(x + row[0] + 2, y - 2 * (k + 1), row[1] - 4, 2), Color("d6fff4") if k < 3 else Color("62d2cf"))
	for j in 2:
		var lift := (frame * 2 + j * 13 + i * 9) % 26
		layer.draw_rect(Rect2(x - 4 + j * 6 + ((lift >> 3) & 1) * 2, y - 16 - lift, 2, 2), Color("62d2cf", 0.8 - lift * 0.028))
	var beat: int = FLICKER[((frame >> 1) + i * 5) % FLICKER.size()]
	_halo(layer, Vector2(x, y - 6), 52 + beat * 2, Color("36c4d0", 0.32))
	for j in 2:
		var drift := (frame + i * 149 + j * 173) % 480
		layer.draw_rect(Rect2(i * 202 + j * 101 - 30 + (drift >> 3) * 2, floor_px - 6 - j * 8, 70 + (i * 37 + j * 41) % 40, 4),
			Color("3f93a8", 0.14 * sin(PI * drift / 480.0)))
	for j in 11:
		var age := (frame + j * 67 + i * 29) % 300
		layer.draw_rect(Rect2(i * 202 + (j * 73 + i * 31) % 202 + roundi(5 * sin(age * 0.05 + j)) * 2,
			floor_px - 44 - (j * 41) % 150 + (age >> 3) * 2 - 36, 2, 2), Color("a8dcd8", 0.5 * sin(PI * age / 300.0)))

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
