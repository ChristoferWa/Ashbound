extends Node2D

const Legacy = preload("res://environment/biome.gd")
const PACK = preload("res://assets/third_party/kenney_tiny_dungeon/tilemap_packed.png")
const IDS := ["citadel", "sewers", "woods", "crypt", "frozen_bastion",
	"ember_depths", "forsaken_cathedral", "hollow_realm"]
const SPEED := [0.12, 0.47, 0.82, 1.0, 1.0]
# Floor haze behind the fighters: [color, strength]. Kept cool and low in Ember.
const HAZE := [["5f93d6", 0.12], ["4a3a58", 0.12], ["b08fae", 0.11], ["a593dc", 0.12]]
# Rows repeated above mid and near while the camera climbs: [rows, copies].
# A single row is stretched. Open skies and floating ruins end by themselves.
const CAPS := [[[0, 0], [0, 0]], [[1, 1], [1, 1]], [[16, 4], [1, 1]], [[0, 0], [0, 0]]]
const CAP_HEIGHT := 224
const FIRE := [["d9782c", "ffc45e", "fff0c0"], ["d8501c", "ff9a34", "ffe29a"],
	["d98a3a", "ffcf78", "fff4d0"], ["1f8a78", "5fe0b0", "eafff4"]]
# Flame poses, bottom row first: [x offset, width] in world pixels.
const FLAME := [
	[[-4, 8], [-4, 8], [-4, 6], [-2, 4], [0, 2]],
	[[-4, 8], [-4, 8], [-2, 6], [0, 4], [0, 2], [2, 2]],
	[[-4, 8], [-4, 6], [-4, 6], [-2, 2]],
	[[-4, 8], [-4, 8], [-4, 4], [-4, 2], [-2, 2]],
]
const CELL := 160
# Effects are drawn this far outside the view, and again once a pan has used
# most of it up, so 12 Hz redraws never show an edge.
const MARGIN := 128.0
const WRAP := 448
# Widest light around a door or decoration, measured from its foot.
const REACH := 112.0
const ROLES := {"boss": 2, "treasure": 3, "secret": 4}
var biome := 0
var composition := 0
var landmark := 1
var width := 1120.0
var floor_y := 300.0
var camera_x := 0.0
var platforms: Array[Rect2] = []
var terrain: Array[Rect2] = []
var doors: Array[Vector2] = []
var decor: Array[Vector2] = []
var layers: Array[Node2D] = []
var textures: Array[Texture2D] = []
var anchors: Array[Marker2D] = []
var legacy: Node2D
var halo := GradientTexture2D.new()
var phase := 0.0
var tick := 0
var camera_y := 0.0
var _drawn := Vector2.ZERO

func _init() -> void:
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1, 0.5)
	halo.gradient = Gradient.new()
	halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])

static func resolve(id: Variant) -> int:
	if id is int:
		return id if id >= 1 and id <= IDS.size() else 0
	return IDS.find(str(id)) + 1

static func bounds(items: Array) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for item in items:
		var rect: Rect2 = item if item is Rect2 else item.bounds
		if rect.has_area():
			result.append(rect)
	return result

func configure_room(room: Dictionary, room_seed: int, offset := 0.0) -> bool:
	var id := resolve(room.biome_id)
	if not id:
		return false
	for node in get_children():
		remove_child(node)
		node.queue_free()
	legacy = null
	layers.clear()
	textures.clear()
	anchors.clear()
	doors.clear()
	texture_filter = TEXTURE_FILTER_NEAREST
	biome = id
	width = room.get("width", 1120.0)
	floor_y = room.get("ground_y", 300.0)
	composition = posmod(room_seed, 3)
	landmark = ROLES.get(room.get("category", room.get("encounter_type", "combat")), 1)
	platforms = bounds(room.get("platforms", []))
	terrain = bounds(room.get("terrain", [Rect2(0, floor_y, width, 180)]))
	doors.append(room.get("entrance", Vector2(48, floor_y)))
	doors.append_array(room.get("exits", [Vector2(width - 48, floor_y)]))
	decor.clear()
	for fraction in [0.17, 0.5, 0.83]:
		if fraction == 0.5 and landmark > 1:
			continue
		var foot := Vector2(round(width * fraction), floor_y)
		for rect in terrain:
			if rect.has_point(foot):
				decor.append(foot)
				break
	phase = 0
	tick = 0
	set_process(id > 4)
	if id <= 4:
		legacy = Legacy.new()
		legacy.configure(id - 1, width, floor_y, platforms, offset)
		add_child(legacy)
	else:
		var prefix: String = "res://assets/biomes/expansion/" + IDS[id - 1] + "_"
		for part in ["sky", "mid%d" % composition, "near%d" % composition,
				"tile", "prop0", "prop1", "prop%d" % landmark]:
			textures.append(load(prefix + part + ".png"))
		for i in SPEED.size():
			var layer := Node2D.new()
			if i < 3:
				layer.modulate = Color("ac9ebb") if biome == 6 else Color("bfbcd4")
			layer.draw.connect(_paint.bind(layer, i))
			layers.append(layer)
			add_child(layer)
	for rect in bounds(room.get("hazards", [])):
		var marker := Marker2D.new()
		marker.set_meta("origin", rect.get_center())
		anchors.append(marker)
		add_child(marker)
	set_camera_x(offset)
	return true

func set_camera_x(offset: float) -> void:
	camera_x = offset
	if legacy:
		legacy.set_camera_x(offset)
	for i in layers.size():
		var origin: float = (width - 640) * SPEED[i] * 0.5 - 240 if i < 3 else 0.0
		layers[i].position.x = round(origin - offset * SPEED[i])
	_keep_covered()
	for marker in anchors:
		marker.position = marker.get_meta("origin") - Vector2(offset, 0)

# A dash, teleport or camera cut may outrun the 12 Hz clock.
func _keep_covered() -> void:
	if layers.size() > 4 and (absf(camera_x - _drawn.x) > MARGIN - 32 or absf(camera_y - _drawn.y) > MARGIN - 32):
		layers[4].queue_redraw()

# Tall rooms: keep the backdrop behind the view, above the room's origin.
func set_camera_y(offset: float) -> void:
	if legacy:
		legacy.set_camera_y(offset)
	for i in mini(3, layers.size()):
		layers[i].position.y = roundf(offset * (1.0 - i * 0.24))
	camera_y = offset
	_keep_covered()

func set_platforms(ledges: Array[Rect2]) -> void:
	platforms = ledges.duplicate()
	if legacy:
		legacy.set_platforms(platforms)
	else:
		layers[3].queue_redraw()

func _process(delta: float) -> void:
	phase += delta
	if not layers.is_empty() and int(phase * 12) != tick:
		tick = int(phase * 12)
		layers[4].queue_redraw()

func _paint(canvas: Node2D, index: int) -> void:
	if index < 3:
		var count := ceili(maxf(0, (width - 640) * SPEED[index] - 480) / 2240)
		# Wide rooms on wide screens reach past the last copy.
		if width > 1120:
			count += 1
		for j in range(-count, count + 1):
			canvas.draw_texture_rect(textures[index], Rect2(j * 1120, floor_y - 300, 1120, 360), false)
			_extend(canvas, index, j * 1120)
		if index == 2:
			var haze: Array = HAZE[biome - 5]
			var hue := Color(haze[0], haze[1])
			for x in range(0, int(width), 160):
				canvas.draw_texture_rect(halo, Rect2(x - 160, floor_y - 150, 360, 185), false, hue)
	elif index == 3:
		for door in doors:
			_prop(canvas, 4, door)
		if landmark > 1:
			# Suspend the sigil over the arena even when a pit splits the floor.
			var focus := Vector2(round(width / 2), floor_y - 40)
			for side in [-48, 48]:
				canvas.draw_texture_rect_region(textures[6], Rect2(focus.x + side - 32, focus.y - 100, 64, 60), Rect2(0,0,64,60), Color("968699"))
			canvas.draw_texture_rect_region(textures[6], Rect2(focus.x - 64, focus.y - 144, 128, 120), Rect2(0,0,64,60))
		for foot in decor:
			_prop(canvas, 5, foot)
		for rect in terrain + platforms:
			_surface(canvas, rect)
	else:
		_effects(canvas)

func _prop(canvas: Node2D, slot: int, foot: Vector2) -> void:
	var tint := Color.WHITE if slot == 4 else Color("babad1")
	canvas.draw_texture_rect(textures[slot], Rect2(foot - Vector2(64,144), Vector2(128,144)), false, tint)
	if slot == 4:
		var side := 1 if foot.x < width / 2 else -1
		canvas.draw_texture_rect_region(PACK, Rect2(foot.x + side * 72 - 16, foot.y - 32, 32, 32),
			Rect2(0,96,16,16), Color("998397"))

func _surface(canvas: Node2D, rect: Rect2) -> void:
	var y := 0.0
	while y < rect.size.y:
		var start := 0 if y == 0 else 16
		var h := minf(96 - start, rect.size.y - y)
		for x in range(0, ceili(rect.size.x), 128):
			var size := Vector2(minf(128, rect.size.x - x), h)
			canvas.draw_texture_rect_region(textures[3], Rect2(rect.position + Vector2(x,y), size),
				Rect2(Vector2(0,start/2), size/2))
		y += h

# Static continuation of the backdrop past its 180 rows. Covers the area below
# the art in pits and while climbing, and the vault or cavern roof above it.
func _extend(canvas: Node2D, index: int, x: int) -> void:
	var texture := textures[index]
	# Floating ruins have open sky beneath them.
	if index == 0 or biome < 8:
		canvas.draw_texture_rect_region(texture, Rect2(x, floor_y + 60, 1120, 300), Rect2(0, 179, 560, 1))
	if index == 0:
		return
	var cap: Array = CAPS[biome - 5][index - 1]
	var rows: int = cap[0]
	if rows == 0:
		return
	var height := CAP_HEIGHT if rows == 1 else rows * 2
	for k in int(cap[1]):
		canvas.draw_texture_rect_region(texture, Rect2(x, floor_y - 300 - height * (k + 1), 1120, height),
			Rect2(0, 0, 560, rows))

# Everything that moves, in world space on one layer. `tick` is the only clock.
func _effects(canvas: Node2D) -> void:
	_drawn = Vector2(camera_x, camera_y)
	var view := get_viewport_rect().size / get_global_transform().get_scale()
	var begin := camera_x - MARGIN
	var end := camera_x + view.x + MARGIN
	for door in doors:
		if door.x > begin - REACH and door.x < end + REACH:
			for side in [-46, 46]:
				_flame(canvas, door + Vector2(side, -72), tick + int(side), 1, 42)
	for i in decor.size():
		var foot := decor[i]
		if foot.x < begin - REACH or foot.x > end + REACH:
			continue
		match biome:
			5:
				_halo(canvas, foot + Vector2(0, -82), 50 + (tick >> 2) % 3 * 2, Color("ffab4a", 0.42))
				canvas.draw_rect(Rect2(foot.x - 2, foot.y - 86 - (tick >> 1) % 2 * 2, 4, 8), Color("fff0c0"))
			6:
				_flame(canvas, foot + Vector2(0, -78), tick + i * 5, 2, 58)
			7:
				for arm in [-28, 0, 28]:
					_candle(canvas, foot + Vector2(arm, -88 if arm == 0 else -76), tick + i * 5 + int(arm))
				_halo(canvas, foot + Vector2(0, -86), 54 + (tick >> 2) % 3 * 2, Color("ffb45c", 0.3))
			8:
				_halo(canvas, foot + Vector2(0, -74), 44, Color("5fe0b0", 0.24 + 0.1 * sin(tick * 0.13 + i)))
	var first := maxi(0, floori(begin / CELL))
	var last := mini(ceili(width / CELL), ceili(end / CELL))
	# Snow blows up to two cells to the left during its life.
	if biome == 5:
		last += 2
	for i in range(first, last):
		for j in 6:
			_mote(canvas, i, j)

# One particle slot: born faded out, moves in a straight drift, fades away.
# Rows wrap just outside the view, so climbs stay populated without jumps.
func _mote(canvas: Node2D, i: int, j: int) -> void:
	var span: int = [96, 84, 200, 150][biome - 5]
	var age := (tick + i * 59 + j * 37) % span
	var cycle := (tick + i * 59 + j * 37) / span
	var fade := sin(PI * age / float(span))
	var x := i * CELL + (i * 31 + j * 53 + cycle * 67) % CELL
	var y := float((i * 97 + j * 71 + cycle * 113) % WRAP)
	match biome:
		5:
			# Wind-blown snow in two depths.
			x -= age * (2 + j % 2)
			y = _wrap(y + age * (2 + j % 2))
			if y < floor_y - 2:
				canvas.draw_rect(Rect2(x, roundf(y), 4 if j % 3 == 0 else 2, 2), Color("eaf6ff", fade * (0.75 if j % 2 else 0.45)))
		6:
			# Embers climb and cool from yellow to red.
			x += roundi(5 * sin(age * 0.16 + j)) * 2
			y = _wrap(y - age * (2 + j % 2))
			if y < floor_y - 2:
				canvas.draw_rect(Rect2(x, roundf(y), 2, 4 if j == 0 else 2), Color("ffc860" if age < 30 else "ff7a2c", fade * 0.8))
		7:
			# Dust turning in the light.
			x += roundi(6 * sin(age * 0.05 + j)) * 2
			y = _wrap(y - age * 0.4)
			if y < floor_y - 2:
				canvas.draw_rect(Rect2(x, roundf(y), 2, 2), Color("f6dcb4", fade * 0.42))
		8:
			# Rising motes, and one four-point glint per cell.
			y = _wrap(y - age * 0.6)
			if y < floor_y - 4:
				var tint := Color("9dffd6", fade * 0.6)
				canvas.draw_rect(Rect2(x, roundf(y), 2, 2), tint)
				if j == 0 and age > 60 and age < 90:
					canvas.draw_rect(Rect2(x - 4, roundf(y), 10, 2), tint)
					canvas.draw_rect(Rect2(x, roundf(y) - 4, 2, 10), tint)

func _wrap(y: float) -> float:
	return camera_y - 24 + fposmod(y - camera_y + 24, WRAP)

func _flame(canvas: Node2D, at: Vector2, beat: int, size: int, radius: float) -> void:
	var colors: Array = FIRE[biome - 5]
	var rows: Array = FLAME[posmod(beat >> 1, FLAME.size())]
	_halo(canvas, at - Vector2(0, 4 * size), radius + posmod(beat >> 1, 3) * 2, Color(colors[1], 0.36))
	for k in rows.size():
		var row: Array = rows[k]
		var y := at.y - 2 * size * (k + 1)
		canvas.draw_rect(Rect2(at.x + row[0] * size, y, row[1] * size, 2 * size), Color(colors[0] if k > 2 else colors[1]))
		if row[1] > 4 and k < 3:
			canvas.draw_rect(Rect2(at.x + row[0] * size + 2, y, row[1] * size - 4, 2 * size), Color(colors[2]))

# Mostly steady, with a short lean every few seconds.
func _candle(canvas: Node2D, at: Vector2, beat: int) -> void:
	var lean := 2 if posmod(beat, 41) < 4 else 0
	canvas.draw_rect(Rect2(at.x - 2, at.y - 4, 4, 6), Color("ffb648"))
	canvas.draw_rect(Rect2(at.x - 2 + lean, at.y - 8, 2, 4), Color("ffd98a"))
	canvas.draw_rect(Rect2(at.x - 2, at.y - 2, 2, 2), Color("fff6d8"))

func _halo(canvas: Node2D, center: Vector2, radius: float, tint: Color) -> void:
	canvas.draw_texture_rect(halo, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)
