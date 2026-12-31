extends Node2D

const Legacy = preload("res://environment/biome.gd")
const PACK = preload("res://assets/third_party/kenney_tiny_dungeon/tilemap_packed.png")
const IDS := ["citadel", "sewers", "woods", "crypt", "frozen_bastion",
	"ember_depths", "forsaken_cathedral", "hollow_realm"]
const SPEED := [0.12, 0.47, 0.82, 1.0, 0.0]
const TINT := ["d2f3ff", "ff933b", "ffdf98", "7ffffa"]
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
var layers: Array[Node2D] = []
var textures: Array[Texture2D] = []
var anchors: Array[Marker2D] = []
var legacy: Node2D
var halo := GradientTexture2D.new()
var phase := 0.0
var tick := 0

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
	for marker in anchors:
		marker.position = marker.get_meta("origin") - Vector2(offset, 0)

# Tall rooms: keep the backdrop behind the view, above the room's origin.
func set_camera_y(offset: float) -> void:
	if legacy:
		legacy.set_camera_y(offset)
	for i in mini(3, layers.size()):
		layers[i].position.y = roundf(offset * (1.0 - i * 0.24))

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
		for j in range(-count, count + 1):
			canvas.draw_texture_rect(textures[index], Rect2(j * 1120, floor_y - 300, 1120, 360), false)
		if index == 2:
			var hue := Color(TINT[biome - 5], 0.16)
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
		for fraction in [0.17, 0.5, 0.83]:
			if fraction == 0.5 and landmark > 1:
				continue
			var foot := Vector2(round(width * fraction), floor_y)
			for rect in terrain:
				if rect.has_point(foot):
					_prop(canvas, 6 if fraction == 0.5 else 5, foot)
					break
		for rect in terrain + platforms:
			_surface(canvas, rect)
	else:
		_motes(canvas)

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

func _motes(canvas: Node2D) -> void:
	var tint := Color(TINT[biome - 5])
	var speed: float = [23, -32, -6, -9][biome - 5]
	var span := get_viewport_rect().size.x / get_global_transform().get_scale().x
	for i in 28:
		var x := fposmod(i * 193 + 12 * sin(i + phase * 0.6) - camera_x * 0.6, span)
		var y := fposmod(i * 71 + phase * speed, 300)
		tint.a = 0.45 + 0.24 * sin(i + phase * 2)
		canvas.draw_rect(Rect2(round(x), round(y), 2, 2), tint)
	for door in doors:
		var pt := door - Vector2(camera_x, 0)
		if pt.x < -90 or pt.x > span + 90:
			continue
		for side in [-46,46]:
			var center := pt + Vector2(side,-80)
			canvas.draw_texture_rect(halo, Rect2(center - Vector2(42,42), Vector2(84,84)), false, Color(1,.42,.09,.55))
			canvas.draw_rect(Rect2(center.x-2,center.y-5,6,12),Color("ff8329"))
			canvas.draw_rect(Rect2(center.x,center.y+tick%3,2,6),Color("fff1a1"))
