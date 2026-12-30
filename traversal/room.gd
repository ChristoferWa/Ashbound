extends RefCounted

const Surface = preload("res://traversal/surface.gd")
const Field = preload("res://hazards/field.gd")
const BIOMES := {5:"frozen_bastion", 6:"ember_depths", 7:"forsaken_cathedral", 8:"hollow_realm"}
const PATTERNS := {
	5:["icicle","frost"], 6:["lava","vent","embers"],
	7:["chandelier","spikes","sigil"], 8:["eruption","gravity"],
}
const MATERIALS := {5:["ice","frozen"], 6:["moving"], 7:["stone"], 8:["phase","floating"]}
var surfaces: Array[Surface] = []
var fields: Array[Field] = []
var camera_y := 0.0
var ceiling := 0.0
var floor_y := 300.0
var width := 1120.0
var enabled := false
var grace := 0.0
var _spawn := Vector2.ZERO
var _safe_zones: Array[Rect2] = []

# Existing catalog ledges retain their coordinates. Only optional side ledges
# get a material when the layout owner has not supplied explicit overrides.
static func descriptors(data: Dictionary) -> Dictionary:
	if data.has("traversal"):
		return data.traversal
	var id: int = data.biome_id
	if not BIOMES.has(id) or data.encounter_type in ["boss","merchant","treasure","rest"]:
		return {}
	var seed_value: int = data.get("room_seed", data.room_id.hash())
	var overlays := {}
	var patterns: Array = PATTERNS[id]
	var materials: Array = MATERIALS[id]
	for i in data.platforms.size():
		if i % 2 == 0:
			continue
		var kind: String = materials[posmod(seed_value + i / 2, materials.size())]
		var desc := {"type":kind}
		if kind == "moving":
			desc.path = Vector2(32 if data.platforms[i].get_center().x < data.width * .5 else -32, 0)
		if kind == "floating":
			desc.path = Vector2(0, -22)
		overlays[i] = desc
	var hazards := []
	for i in data.hazards.size():
		var marker: Dictionary = data.hazards[i]
		var type: String = marker.type
		if not Field.TYPES.has(type):
			type = patterns[posmod(seed_value + i, patterns.size())]
		hazards.append({"type":type, "feet":Vector2(marker.bounds.get_center().x, data.ground_y)})
	return {"overrides":overlays, "hazards":hazards}

func configure(game, data: Dictionary) -> void:
	surfaces.clear()
	fields.clear()
	_safe_zones.clear()
	width = data.width
	floor_y = data.ground_y
	_spawn = data.spawn_points.player
	camera_y = 0
	ceiling = 0
	grace = 1.0
	game.position.y = 0
	var config := descriptors(data)
	enabled = not config.is_empty() or data.get("features", {}).get("vertical", false)
	for i in data.enemies.size():
		if i >= game.enemies.size():
			break
		var y: float = data.enemies[i].position.y
		if y < floor_y:
			game.enemies[i].floor_y = y
			enabled = true
	if not enabled:
		return
	_safe_zones.assign(config.get("safe_zones", []))
	_safe_zones.append(Rect2(_spawn - Vector2(75, 58), Vector2(150, 70)))
	for door in data.exits:
		_safe_zones.append(Rect2(door - Vector2(65, 50), Vector2(130, 64)))
	for i in data.platforms.size():
		var desc: Dictionary = config.get("overrides", {}).get(i, {}).duplicate()
		desc.rect = data.platforms[i]
		var surface := Surface.new(desc)
		surfaces.append(surface)
		ceiling = minf(ceiling, surface.start.position.y + minf(0, surface.path.y) - 164)
	for desc in config.get("hazards", []):
		var hazard := Field.new(desc, fields.size() * .45)
		if _clear_site(hazard):
			# First warning follows entry grace, subsequent ones follow recovery.
			hazard.elapsed = hazard.cooldown
			fields.append(hazard)
	for enemy in game.enemies:
		if enemy.has("floor_y") and support(Vector2(enemy.x, enemy.floor_y)) == null:
			enemy.floor_y = floor_y

func _clear_site(hazard: Field) -> bool:
	var area := hazard.bounds()
	if area.position.x < 48 or area.end.x > width - 48:
		return false
	for safe in _safe_zones:
		if safe.intersects(area):
			return false
	for other in fields:
		if other.bounds().grow(80).intersects(area):
			return false
	return true

func static_ledges(ledges: Array[Rect2]) -> Array[Rect2]:
	if not enabled:
		return ledges
	var result: Array[Rect2] = []
	for surface in surfaces:
		if surface.kind == "one_way":
			result.append(surface.start)
	return result

func support(feet: Vector2) -> Surface:
	for surface in surfaces:
		if surface.supports(feet):
			return surface
	return null

func drop(game) -> bool:
	if game.velocity.y != 0 or game.jumps > 0 or game.hero.y >= floor_y:
		return false
	var ledge := support(game.hero)
	if not enabled and landing(game.hero.y, game.hero, game.platforms) != game.hero.y:
		return false
	if enabled and (ledge == null or ledge.kind == "solid"):
		return false
	# Cross only the supporting plane. All lower ledges still catch the fall.
	game.hero.y += 1
	game.velocity.y = 60
	game.jumps = 1
	return true

func advance(game, delta: float) -> void:
	if not enabled:
		return
	grace = maxf(0, grace - delta)
	var rider := support(game.hero) if game.velocity.y == 0 else null
	game.platforms.clear()
	for surface in surfaces:
		surface.tick(delta, rider == surface)
		if not surface.available:
			continue
		game.platforms.append(surface.rect)
		if rider == surface:
			var change := surface.rect.position - surface.previous.position
			game.hero.x = limit_x(game.hero, game.hero.x + change.x)
			game.hero.y += change.y

func finish(game, delta: float) -> void:
	if not enabled:
		return
	var safe := Rect2(0, 0, 640, 360)
	var mobile = game.get_node_or_null("Mobile")
	if mobile and mobile.safe.has_area():
		safe = mobile.safe
	var target := clampf(game.hero.y - safe.position.y - 156, ceiling, 0)
	camera_y = lerpf(camera_y, target, 1.0 - exp(-7 * delta))
	# Keep feet in view during a fast plunge and leave headroom on ascent.
	camera_y = clampf(camera_y, game.hero.y - safe.end.y + 24, game.hero.y - safe.position.y - 72)
	camera_y = clampf(camera_y, ceiling, 0)
	game.position.y = -roundf(camera_y)
	if is_instance_valid(game.art) and game.art.has_method("set_camera_y"):
		game.art.set_camera_y(camera_y)
	if grace > 0:
		return
	for hazard in fields:
		if game.hp <= 0 or game.won:
			break
		var screen := hazard.feet - Vector2(game.camera_x, camera_y)
		var visible := screen.x - hazard.radius > safe.position.x and screen.x + hazard.radius < safe.end.x
		hazard.tick(game, delta, visible and screen.y >= safe.position.y + 48 and screen.y < safe.end.y)

func slippery(feet: Vector2) -> bool:
	var ledge := support(feet)
	if ledge and ledge.kind == "ice":
		return true
	return _in_field(feet, "frost")

func gravity(feet: Vector2) -> float:
	return 0.72 if _in_field(feet, "gravity") else 1.0

func _in_field(feet: Vector2, kind: String) -> bool:
	for field in fields:
		if field.kind == kind and field.phase == Field.Phase.ACTIVE and field.covers(feet):
			return true
	return false

func limit_x(feet: Vector2, desired: float, margin := 20.0) -> float:
	var result := clampf(desired, margin, width - margin)
	for surface in surfaces:
		var box := surface.rect
		if surface.kind != "solid" or feet.y <= box.position.y or feet.y - 40 >= box.end.y:
			continue
		if feet.x <= box.position.x - 8:
			result = minf(result, box.position.x - 8)
		elif feet.x >= box.end.x + 8:
			result = maxf(result, box.end.x + 8)
	return result

func shadowstep(feet: Vector2, target: float) -> float:
	var dest := limit_x(feet, target)
	# Search toward the origin for the furthest safe destination.
	while absf(dest - feet.x) > 1:
		var unsafe := support(feet) != null and support(Vector2(dest, feet.y)) == null
		for field in fields:
			if field.damage > 0 and field.bounds().grow(8).has_point(Vector2(dest, feet.y)):
				unsafe = true
				break
		if not unsafe:
			return dest
		dest = move_toward(dest, feet.x, 2)
	return feet.x

func blocked(a: Vector2, b: Vector2) -> bool:
	for surface in surfaces:
		if surface.kind != "solid":
			continue
		var box := surface.rect
		var wall := AABB(Vector3(box.position.x, box.position.y, -1), Vector3(box.size.x, box.size.y, 2))
		if wall.intersects_segment(Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)) != null:
			return true
	return false

func ceiling_hit(old: Vector2, feet: Vector2) -> float:
	var result := feet.y
	for surface in surfaces:
		var box := surface.rect
		if surface.kind == "solid" and feet.x > box.position.x - 8 and feet.x < box.end.x + 8:
			if old.y - 40 >= box.end.y:
				result = maxf(result, box.end.y + 40)
	return result

# Use relative motion so a descending ledge and a falling body cross once.
func landing(old_y: float, feet: Vector2, ledges: Array[Rect2]) -> float:
	var result := floor_y
	if enabled:
		for surface in surfaces:
			var box := surface.rect
			var margin := 8.0 if surface.kind == "solid" else 0.0
			if not surface.available or old_y > maxf(surface.previous.position.y, box.position.y):
				continue
			if feet.x >= box.position.x - margin and feet.x <= box.end.x + margin:
				result = minf(result, box.position.y)
	else:
		for box in ledges:
			if old_y <= box.position.y and feet.x >= box.position.x and feet.x <= box.end.x:
				result = minf(result, box.position.y)
	return result

func move_enemy(enemy: Dictionary, before: float, delta: float, ledges: Array[Rect2]) -> void:
	if not enabled or enemy.hp <= 0:
		return
	var y: float = enemy.get("floor_y", floor_y)
	var feet := Vector2(before, y)
	for ledge in surfaces:
		if ledge.available and ledge.previous.position.y == y and before >= ledge.previous.position.x and before <= ledge.previous.end.x:
			var change := ledge.rect.position - ledge.previous.position
			enemy.x += change.x
			y += change.y
			break
	enemy.x = limit_x(feet, enemy.x, 30)
	var vy: float = enemy.get("fall_speed", 0.0) + 850 * delta
	var ground := landing(y, Vector2(enemy.x, y), ledges)
	enemy.floor_y = minf(ground, y + vy * delta)
	enemy.fall_speed = 0.0 if enemy.floor_y == ground else vy

func paint(canvas: Node2D, offset: float) -> void:
	for ledge in surfaces:
		ledge.paint(canvas, offset)
	for hazard in fields:
		hazard.paint(canvas, offset)
